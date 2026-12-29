--s
local src_url = "https://api.luarmor.net/files/v4/loaders/2ba34c68de2188444e8adc5398f89e89.lua"
local slow_s = 12
local long_s = 60
local card_w = 340
local card_h = 128
local panel_y = 120
local panel_h = 150
local open_h = panel_y + panel_h + 16
local pad = 18
local stats_path = "Mist/load.json"
local keep = 8
local tries = 4

local tween_svc = game:GetService("TweenService")
local lighting = game:GetService("Lighting")
local http_svc = game:GetService("HttpService")
local env = getgenv()
local hui = gethui and gethui() or game:GetService("CoreGui")
local send = request or http_request or (syn and syn.request) or (http and http.request) or (fluxus and fluxus.request)
local has_fs = isfile and readfile and writefile and true or false

local family = "rbxasset://fonts/families/Roboto.json"
local white = Color3.new(1, 1, 1)
local accent = Color3.fromRGB(132, 172, 208)
local deep = Color3.fromRGB(84, 112, 168)
local tint = Color3.fromRGB(20, 24, 31)
local amber = Color3.fromRGB(255, 207, 90)
local red = Color3.fromRGB(255, 96, 88)
local soft = 0.35
local mute = 0.6

local tones = {
    pending = Color3.fromRGB(150, 158, 170),
    ok = Color3.fromRGB(72, 208, 120),
    warn = amber,
    bad = red,
}

local function new(class, props, parent)
    local inst = Instance.new(class)
    if inst:IsA("GuiObject") then
        inst.BorderSizePixel = 0
    end
    for k, v in props do
        inst[k] = v
    end
    inst.Parent = parent
    return inst
end

local function play(inst, props, seconds, style)
    local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    tween_svc:Create(inst, info, props):Play()
end

local function text(parent, props)
    props.FontFace = Font.new(family, props.weight or Enum.FontWeight.Regular)
    props.weight = nil
    props.BackgroundTransparency = 1
    props.TextColor3 = props.TextColor3 or white
    return new("TextLabel", props, parent)
end

local function gap(parent, px, order)
    return new("Frame", { Size = UDim2.new(1, 0, 0, px), BackgroundTransparency = 1, LayoutOrder = order }, parent)
end

local function rim(inst, lit)
    local line = new("UIStroke", {
        Color = white,
        Thickness = 1,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, inst)
    new("UIGradient", {
        Rotation = 60,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, lit),
            NumberSequenceKeypoint.new(0.35, 0.9),
            NumberSequenceKeypoint.new(0.7, 0.94),
            NumberSequenceKeypoint.new(1, lit + (1 - lit) * 0.45),
        }),
    }, line)
end

local function glow(parent, color, x, y, px)
    local spot = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(x, y),
        Size = UDim2.fromOffset(px, px),
        BackgroundTransparency = 1,
    }, parent)
    for i = 0, 13 do
        local r = 1 - (i / 14) ^ 0.6
        local ring = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(r, r),
            BackgroundColor3 = color,
            BackgroundTransparency = 0.978,
        }, spot)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
    end
end

local function make_shadow(parent)
    local group = new("CanvasGroup", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 14),
        Size = UDim2.new(1, 100, 1, 100),
        BackgroundTransparency = 1,
        GroupTransparency = 1,
        ZIndex = 1,
    }, parent)
    for i = 0, 8 do
        local layer = new("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(1, -92 + i * 10, 1, -92 + i * 10),
            BackgroundColor3 = Color3.new(0, 0, 0),
            BackgroundTransparency = 0.982,
        }, group)
        new("UICorner", { CornerRadius = UDim.new(0, 24 + i * 5) }, layer)
    end
    return group
end

local function is_png(body)
    return type(body) == "string"
        and #body > 56
        and body:sub(1, 8) == "\137PNG\r\n\26\n"
        and body:find("IEND", -64, true) ~= nil
end

local function load_logo(mark)
    local path = "Mist/logo.png"
    if not (isfile(path) and is_png(readfile(path))) then
        local url = "https://raw.githubusercontent.com/ZesMisty/Misty/main/Mist.png"
        local ok, res = pcall(send, { Url = url, Method = "GET" })
        local body = ok and type(res) == "table" and is_png(res.Body) and res.Body or game:HttpGet(url)
        assert(is_png(body), "logo is not a png")
        if not isfolder("Mist") then
            makefolder("Mist")
        end
        writefile(path, body)
    end
    mark.Image = (getcustomasset or getsynasset)(path)
end

local function round(v)
    return math.floor(v * 1000 + 0.5) / 1000
end

local function pick(vals, q)
    local n = #vals
    if n == 0 then
        return nil
    end
    local sorted = table.clone(vals)
    table.sort(sorted)
    return sorted[math.max(math.ceil(n * q), 1)]
end

local function tidy(raw)
    local out = {}
    if type(raw) ~= "table" then
        return out
    end
    for _, v in ipairs(raw) do
        if type(v) == "number" and v == v and v >= 0 and v < 3600 then
            out[#out + 1] = v
        end
    end
    while #out > keep do
        table.remove(out, 1)
    end
    return out
end

local function read_marks(raw)
    local out, prev = {}, 0
    if type(raw) ~= "table" or #raw > 200 then
        return out
    end
    for _, v in ipairs(raw) do
        if type(v) ~= "number" or v ~= v or v < prev or v > 1 then
            return {}
        end
        out[#out + 1] = v
        prev = v
    end
    return out
end

local function read_prof(raw)
    raw = type(raw) == "table" and raw or {}
    return {
        fetch = tidy(raw.fetch),
        boot = tidy(raw.boot),
        run = tidy(raw.run),
        gap = tidy(raw.gap),
        marks = read_marks(raw.marks),
        at = tonumber(raw.at) or 0,
    }
end

local function load_stats()
    local stats = { v = 1, fails = 0, all = read_prof(), games = {} }
    local ok, raw = pcall(function()
        return has_fs and isfile(stats_path) and http_svc:JSONDecode(readfile(stats_path))
    end)
    if not (ok and type(raw) == "table" and raw.v == 1) then
        return stats
    end
    stats.fails = tonumber(raw.fails) or 0
    stats.all = read_prof(raw.all)
    if type(raw.games) == "table" then
        for key, prof in raw.games do
            if type(key) == "string" then
                stats.games[key] = read_prof(prof)
            end
        end
    end
    return stats
end

local function save_stats(stats)
    if not has_fs then
        return
    end
    pcall(function()
        if isfolder and makefolder and not isfolder("Mist") then
            makefolder("Mist")
        end
        writefile(stats_path, http_svc:JSONEncode(stats))
    end)
end

local function header(res, name)
    for k, v in type(res.Headers) == "table" and res.Headers or {} do
        if type(k) == "string" and k:lower() == name then
            return tostring(v)
        end
    end
    return nil
end

local function read_json(res)
    local ok, reply = pcall(http_svc.JSONDecode, http_svc, res.Body)
    if ok and type(reply) == "table" then
        return reply
    end
    return nil
end

local function read_reach(res, ms, lax)
    local code = res.StatusCode
    if not lax and header(res, "cf-mitigated") == "challenge" then
        return "warn", "challenged, HTTP " .. code, false, "challenge"
    end
    if not lax and code == 429 then
        return "warn", "rate limited, HTTP 429", false, "limit"
    end
    if not lax and code == 403 then
        return "warn", "blocked, HTTP 403", false, "block"
    end
    if code >= 520 and code <= 530 then
        return "bad", "origin down, HTTP " .. code, false, "origin"
    end
    if code >= 500 then
        return "bad", "server error, HTTP " .. code
    end
    if ms > 2000 then
        return "warn", "slow, " .. ms .. " ms", false, "slow"
    end
    return "ok", "reachable, " .. ms .. " ms"
end

local function read_luarmor(res)
    local state, msg, _, tag = read_reach(res, 0)
    if state ~= "ok" then
        return state, msg, true, tag
    end
    local reply = read_json(res)
    if not reply or reply.active == nil then
        return "warn", "unreadable reply", true
    end
    if not reply.active then
        return "bad", tostring(reply.message or "offline")
    end
    if reply.warning then
        return "warn", tostring(reply.warning_message or "warning")
    end
    return "ok", "online"
end

local function read_cloudflare(res)
    local state, msg, _, tag = read_reach(res, 0)
    if state ~= "ok" then
        return state, msg, true, tag
    end
    local reply = read_json(res)
    if not (reply and type(reply.incidents) == "table") then
        return "warn", "unreadable reply", true
    end
    local ranks = { minor = 1, major = 2, critical = 3 }
    local top, level = nil, 0
    for _, hit in ipairs(reply.incidents) do
        local rank = type(hit) == "table" and ranks[hit.impact] or 0
        if rank > level then
            top, level = hit, rank
        end
    end
    if level > 1 then
        return "bad", tostring(top.name)
    end
    if top then
        return "warn", tostring(top.name), false, "minor"
    end
    local overall = type(reply.status) == "table" and ranks[reply.status.indicator] or 0
    if overall > 1 then
        return "bad", tostring(reply.status.description or "major outage")
    end
    return "ok", "no active incident"
end

local checks = {
    { "Luarmor", "https://luarmor.net/status/", read_luarmor },
    { "Luarmor API", "https://api.luarmor.net/", read_reach, true },
    { "Luarmor CDN", "https://cdn.luarmor.net/", read_reach },
    { "Cloudflare", "https://www.cloudflarestatus.com/api/v2/summary.json", read_cloudflare },
}

local function probe(url)
    local ok, res = pcall(send, { Url = url, Method = "GET" })
    local code = ok and type(res) == "table" and tonumber(res.StatusCode) or 0
    if code > 0 and code ~= 403 and code ~= 429 then
        return res
    end
    local got, body = pcall(function()
        return game:HttpGet(url)
    end)
    local alt = got and 200 or tonumber(tostring(body):match("HTTP (%d%d%d)"))
    if code == 0 or alt and alt ~= 403 and alt ~= 429 then
        return { StatusCode = alt, Body = got and body or "" }
    end
    return res
end

local function make_panel(parent)
    local frame = new("Frame", {
        Position = UDim2.fromOffset(pad, panel_y),
        Size = UDim2.new(1, -pad * 2, 0, 0),
        BackgroundTransparency = 1,
        ClipsDescendants = true,
    }, parent)
    new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, frame)
    local head = new("Frame", { Size = UDim2.new(1, 0, 0, 16), BackgroundTransparency = 1, LayoutOrder = 1 }, frame)
    local dot = new("Frame", {
        Size = UDim2.fromOffset(7, 7),
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.fromScale(0, 0.5),
        BackgroundColor3 = amber,
    }, head)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
    local title = text(head, {
        Text = "Taking a while",
        TextSize = 12,
        weight = Enum.FontWeight.Medium,
        TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.fromOffset(15, 0),
        Size = UDim2.new(1, -15, 1, 0),
    })
    gap(frame, 6, 2)
    local rows = {}
    for i, check in ipairs(checks) do
        local row = new("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, LayoutOrder = i + 2 }, frame)
        local light = new("Frame", {
            Size = UDim2.fromOffset(6, 6),
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.fromScale(0, 0.5),
            BackgroundColor3 = tones.pending,
        }, row)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, light)
        text(row, {
            Text = check[1],
            TextSize = 12,
            weight = Enum.FontWeight.Medium,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Position = UDim2.fromOffset(14, 0),
            Size = UDim2.new(0, 112, 1, 0),
        })
        local value = text(row, {
            Text = "",
            TextSize = 12,
            TextTransparency = soft,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextTruncate = Enum.TextTruncate.AtEnd,
            Position = UDim2.fromOffset(126, 0),
            Size = UDim2.new(1, -126, 1, 0),
        })
        rows[i] = { light = light, value = value }
    end
    gap(frame, 8, 8)
    local note = text(frame, {
        Text = "",
        TextSize = 12,
        TextTransparency = soft,
        TextWrapped = true,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Top,
        Size = UDim2.new(1, 0, 0, 32),
        LayoutOrder = 9,
    })
    return { frame = frame, title = title, dot = dot, rows = rows, note = note }
end

local function make_button(parent, label, order)
    local button = new("TextButton", {
        Size = UDim2.fromOffset(0, 24),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundColor3 = white,
        BackgroundTransparency = 0.9,
        AutoButtonColor = false,
        FontFace = Font.new(family, Enum.FontWeight.Medium),
        Text = label,
        TextSize = 12,
        TextColor3 = white,
        LayoutOrder = order,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, button)
    new("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14) }, button)
    rim(button, 0.6)
    local press = new("UIScale", {}, button)
    button.MouseEnter:Connect(function()
        play(button, { BackgroundTransparency = 0.82 }, 0.15)
    end)
    button.MouseLeave:Connect(function()
        play(button, { BackgroundTransparency = 0.9 }, 0.15)
        play(press, { Scale = 1 }, 0.15)
    end)
    button.MouseButton1Down:Connect(function()
        play(press, { Scale = 0.95 }, 0.1)
    end)
    button.MouseButton1Up:Connect(function()
        play(press, { Scale = 1 }, 0.2, Enum.EasingStyle.Back)
    end)
    return button
end

local function fit()
    local cam = workspace.CurrentCamera
    local view = cam and cam.ViewportSize or Vector2.new(1280, 720)
    return math.clamp(math.min(view.Y / 560, view.X / 380), 0.6, 1)
end

local function make_ui()
    local base = fit()
    local top_y = -math.floor(card_h * base / 2)
    local gui = new("ScreenGui", {
        Name = "\0mist_loading",
        IgnoreGuiInset = true,
        ResetOnSpawn = false,
        DisplayOrder = 1000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    local blur = new("BlurEffect", { Name = "\0blur_loading", Size = 0 }, lighting)
    local backdrop = new("TextButton", {
        Text = "",
        AutoButtonColor = false,
        BackgroundColor3 = Color3.new(0, 0, 0),
        BackgroundTransparency = 1,
        Size = UDim2.fromScale(1, 1),
    }, gui)
    local root = new("Frame", {
        AnchorPoint = Vector2.new(0.5, 0),
        Position = UDim2.new(0.5, 0, 0.5, top_y + 14),
        Size = UDim2.fromOffset(card_w, card_h),
        BackgroundTransparency = 1,
    }, gui)
    local scale = new("UIScale", { Scale = base * 0.95 }, root)
    local shadow = make_shadow(root)
    local card = new("CanvasGroup", {
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        GroupTransparency = 1,
        ZIndex = 2,
    }, root)
    new("UICorner", { CornerRadius = UDim.new(0, 24) }, card)

    local glass = new("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = tint,
        BackgroundTransparency = 0.36,
    }, card)
    new("UICorner", { CornerRadius = UDim.new(0, 24) }, glass)
    glow(glass, accent, 0.12, 0.1, 260)
    glow(glass, deep, 1, 1, 220)
    local sheen = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = white }, glass)
    new("UICorner", { CornerRadius = UDim.new(0, 24) }, sheen)
    new("UIGradient", {
        Rotation = 20,
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.9),
            NumberSequenceKeypoint.new(0.5, 1),
            NumberSequenceKeypoint.new(1, 0.96),
        }),
    }, sheen)
    rim(glass, 0.3)

    local logo = new("ImageLabel", {
        Position = UDim2.fromOffset(pad, pad),
        Size = UDim2.fromOffset(44, 44),
        BackgroundTransparency = 1,
        ScaleType = Enum.ScaleType.Fit,
    }, card)
    text(card, {
        Text = "Mist",
        TextSize = 16,
        weight = Enum.FontWeight.Medium,
        TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.fromOffset(74, pad),
        Size = UDim2.new(1, -74 - 70, 0, 22),
    })
    local pct = text(card, {
        Text = "0%",
        TextSize = 13,
        weight = Enum.FontWeight.Medium,
        TextTransparency = soft,
        TextXAlignment = Enum.TextXAlignment.Right,
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -pad, 0, pad),
        Size = UDim2.fromOffset(56, 22),
    })
    local status = text(card, {
        Text = "Contacting Luarmor",
        TextSize = 13,
        TextTransparency = soft,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Position = UDim2.fromOffset(74, pad + 22),
        Size = UDim2.new(1, -74 - pad, 0, 20),
    })

    local track = new("Frame", {
        Position = UDim2.fromOffset(pad, 76),
        Size = UDim2.new(1, -pad * 2, 0, 4),
        BackgroundColor3 = white,
        BackgroundTransparency = 0.82,
    }, card)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, track)
    local fill = new("Frame", {
        Size = UDim2.fromScale(0, 1),
        BackgroundColor3 = white,
    }, track)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

    local clock = text(card, {
        Text = "0:00",
        TextSize = 12,
        TextTransparency = mute,
        TextXAlignment = Enum.TextXAlignment.Left,
        Position = UDim2.fromOffset(pad, 88),
        Size = UDim2.new(0.5, -pad, 0, 24),
    })
    local panel = make_panel(card)
    local tray = new("Frame", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -pad, 0, 88),
        Size = UDim2.fromOffset(0, 24),
        AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 1,
    }, card)
    new("UIListLayout", {
        FillDirection = Enum.FillDirection.Horizontal,
        HorizontalAlignment = Enum.HorizontalAlignment.Right,
        VerticalAlignment = Enum.VerticalAlignment.Center,
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, tray)
    local retry = make_button(tray, "Retry", 1)
    retry.Visible = false
    local button = make_button(tray, "Hide", 2)

    gui.Parent = hui
    play(backdrop, { BackgroundTransparency = 0.55 }, 0.45)
    play(blur, { Size = 22 }, 0.6)
    play(card, { GroupTransparency = 0 }, 0.5)
    play(shadow, { GroupTransparency = 0 }, 0.8)
    play(root, { Position = UDim2.new(0.5, 0, 0.5, top_y) }, 0.65)
    play(scale, { Scale = base }, 0.65, Enum.EasingStyle.Back)
    return {
        gui = gui,
        blur = blur,
        backdrop = backdrop,
        root = root,
        card = card,
        shadow = shadow,
        scale = scale,
        base = base,
        top_y = top_y,
        logo = logo,
        status = status,
        fill = fill,
        clock = clock,
        pct = pct,
        panel = panel,
        button = button,
        retry = retry,
    }
end

local stats = load_stats()
local game_key = tostring(game.GameId ~= 0 and game.GameId or game.PlaceId)
local own = stats.games[game_key]
local prof = own and #own.boot > 0 and own or stats.all
local seen = #prof.boot
local marks = own and own.marks or {}
local usual = {
    fetch = math.max(pick(prof.fetch, 0.5) or 1.5, 0.05),
    boot = math.max(pick(prof.boot, 0.5) or 8, 0.05),
    run = pick(prof.run, 0.5),
}
local usual_s = usual.fetch + usual.boot + (usual.run or 0)
local fetch_end, boot_end = 0.08, 0.3
if seen > 0 then
    local trust = seen / (seen + 0.5)
    fetch_end += (usual.fetch / usual_s - fetch_end) * trust
    boot_end += ((usual.fetch + usual.boot) / usual_s - boot_end) * trust
    fetch_end = math.clamp(fetch_end, 0.03, 0.4)
    boot_end = math.clamp(boot_end, fetch_end + 0.05, 0.95)
end

local function quiet_cap(vals)
    local hi = pick(vals, 0.75)
    return hi and math.clamp(hi * 1.5 + 6, 8, 90) or slow_s
end

local function sway(vals, doubt)
    local mid, dev = pick(vals, 0.5), 0
    if not mid or mid <= 0 then
        return 0.4
    end
    for _, v in ipairs(vals) do
        dev += math.abs(v - mid) / mid / #vals
    end
    return math.clamp(math.max(dev, doubt / #vals), 0.05, 0.4)
end

local limits = { fetch = quiet_cap(prof.fetch), boot = quiet_cap(prof.boot), run = quiet_cap(prof.gap) }
local slack = { fetch = sway(prof.fetch, 0.1), boot = sway(prof.boot, 0.1), run = sway(prof.run, 0.1) }
local spare = { fetch = sway(prof.fetch, 0.2), boot = sway(prof.boot, 0.2), run = sway(prof.run, 0.2) }
local hedge_s = math.clamp(usual.fetch * 3 + 1, 2.5, 8)

local token = (tonumber(env.mist_session) or 0) + 1
env.mist_session = token
env.mist_ready = nil
env.mist_progress = nil

local t0 = os.clock()
local phase, stage = "fetch", "Contacting Luarmor"
local fetch_at, seen_at = t0, t0
local fetch_s, fetched_at, script_at, step_at, ready_at
local step, steps, gap_s, last_label = 0, 0, 0, nil
local hits = {}
local target, load_gen, resumes, pokes = 0, 0, 0, 0
local failure, kind, started, failed, down, denied, eager, closed, dismissed
local scan = { runs = 0 }

local function can_resume()
    return failed and not started and kind ~= "gone" and resumes < 3
end

local function touch(now)
    if script_at then
        gap_s = math.max(gap_s, now - seen_at)
    end
    seen_at = now
end

local function track(now)
    local prog = env.mist_progress
    if type(prog) ~= "table" then
        return
    end
    local label = prog.label
    if type(label) == "string" and label ~= "" and label ~= last_label then
        last_label = label
        stage = label:sub(1, 120)
        touch(now)
    end
    local n, of = tonumber(prog.done), tonumber(prog.total)
    if not (n and of) or n ~= n or of ~= of or of <= 0 or of == math.huge then
        return
    end
    n = math.clamp(n, 0, of)
    if not script_at then
        seen_at = now
        script_at, step_at, phase = now, now, "run"
    end
    if n == step and of == steps then
        return
    end
    touch(now)
    for i = math.floor(step) + 1, math.floor(n) do
        hits[i] = hits[i] or now - script_at
    end
    step, steps, step_at = n, of, now
    if not last_label then
        stage = string.format("Loading step %d of %d", math.floor(n), of)
    end
end

local function ramp(u, held)
    local top, room = 1 - held, held - 0.01
    if u <= 1 then
        return top * u
    end
    return top + room * (1 - room / (room + (u - 1) * top))
end

local function mark(i)
    if i <= 0 then
        return 0
    end
    if i > steps then
        return 1
    end
    return #marks == steps and marks[i] or i / steps
end

local function run_frac(now)
    local i = math.floor(step)
    local lo, hi = mark(i), mark(i + 1)
    lo += (hi - lo) * (step - i)
    local step_s = usual.run and (hi - lo) * usual.run or step > 0 and (step_at - script_at) / step
    if not step_s or step_s <= 0 then
        return lo
    end
    return lo + (hi - lo) * ramp((now - step_at) / step_s, spare.run)
end

local function goal(now)
    if phase == "fetch" then
        return fetch_end * ramp((now - fetch_at) / usual.fetch, spare.fetch)
    end
    if phase == "boot" then
        return fetch_end + (boot_end - fetch_end) * ramp((now - fetched_at) / usual.boot, spare.boot)
    end
    return boot_end + (1 - boot_end) * run_frac(now)
end

local function overdue(part, spent)
    return math.max(usual[part] - spent, spent * slack[part])
end

local function time_left(now)
    if phase == "run" then
        local frac = math.min(run_frac(now), 0.99)
        local spent = now - script_at
        local by_pace = step >= 2 and frac > 0.02 and spent > 1 and spent * (1 - frac) / frac
        local by_past = seen > 0 and usual.run and math.max(usual.run * (1 - frac), (now - step_at) * slack.run)
        if by_pace and by_past then
            return by_past + (by_pace - by_past) * frac
        end
        return by_pace or by_past or nil
    end
    if seen == 0 then
        return nil
    end
    local rest = usual.run or 0
    if phase == "boot" then
        return overdue("boot", now - fetched_at) + rest
    end
    return overdue("fetch", now - fetch_at) + usual.boot + rest
end

local function push(vals, v)
    vals[#vals + 1] = round(v)
    if #vals > keep then
        table.remove(vals, 1)
    end
end

local function learn()
    if not (fetch_s and fetched_at and ready_at) then
        return
    end
    local boot_s = (script_at or ready_at) - fetched_at
    local run_s = script_at and ready_at - script_at or 0
    local mine = stats.games[game_key] or read_prof()
    stats.games[game_key] = mine
    for _, p in ipairs({ mine, stats.all }) do
        push(p.fetch, fetch_s)
        push(p.boot, boot_s)
        push(p.run, run_s)
        if script_at then
            push(p.gap, gap_s)
        end
    end
    local fresh = {}
    if run_s > 0.05 and steps >= 1 and steps <= 200 and steps % 1 == 0 then
        local old = #mine.marks == steps and mine.marks
        for i = 1, steps do
            local frac = math.min((hits[i] or run_s) / run_s, 1)
            fresh[i] = round(old and old[i] + (frac - old[i]) * 0.5 or frac)
        end
    end
    mine.marks = fresh
    mine.at = os.time()
    local keys = {}
    for key in stats.games do
        keys[#keys + 1] = key
    end
    if #keys > 12 then
        table.sort(keys, function(a, b)
            return stats.games[a].at < stats.games[b].at
        end)
        stats.games[keys[1]] = nil
    end
    stats.fails = 0
    save_stats(stats)
end

local function report(now)
    learn()
    local line = string.format("mist ready %.1fs (luarmor %.1fs", now - t0, (script_at or now) - t0)
    if seen > 0 then
        line = line .. string.format(", usual %.1fs", usual_s)
    end
    print(line .. ")")
end

local function sniff(body)
    if type(body) ~= "string" then
        return "empty", "Luarmor sent an empty reply"
    end
    local head = body:sub(1, 512)
    if head:find("^%s*<") then
        return "page", "Luarmor sent a web page"
    end
    if head:find("^%s*{") then
        local reply = read_json({ Body = body })
        if reply then
            return "api", tostring(reply.message or reply.error or "Luarmor sent an error reply")
        end
    end
    if #body < 32 then
        return "empty", "Luarmor sent an empty reply"
    end
    return nil
end

local function pull(via)
    local ok, body, code, hold
    if via == "send" then
        local res
        ok, res = pcall(send, { Url = src_url, Method = "GET" })
        if ok and type(res) == "table" then
            body, code, hold = res.Body, tonumber(res.StatusCode), tonumber(header(res, "retry-after"))
            ok = code == nil or code >= 200 and code < 300
        else
            ok, body = false, res
        end
    else
        ok, body = pcall(function()
            return game:HttpGet(src_url)
        end)
        code = not ok and tonumber(tostring(body):match("HTTP (%d%d%d)")) or nil
    end
    if ok then
        local flaw, msg = sniff(body)
        return flaw and { kind = flaw, msg = msg } or { body = body }
    end
    if code == 404 then
        return { kind = "gone", msg = "No script at this link (HTTP 404)" }
    end
    if code and code > 0 then
        return { kind = "http", msg = "Luarmor answered HTTP " .. code, code = code, hold = hold }
    end
    return { kind = "net", msg = "No reply from Luarmor", raw = tostring(body) }
end

local function clear_run()
    script_at, step_at, ready_at = nil, nil, nil
    step, steps, gap_s, last_label, hits = 0, 0, 0, nil, {}
end

local function offline()
    local r = scan.rows
    return r and os.clock() - scan.at < 20 and r[1].lost and r[2].lost and r[3].lost and r[4].lost
end

local function load_src()
    load_gen += 1
    local gen, good = load_gen, nil
    local function stale()
        return env.mist_session ~= token or load_gen ~= gen
    end
    for n = 1, tries do
        local lap, t = { open = 0 }, os.clock()
        local function try(via)
            lap.open += 1
            task.spawn(function()
                local res = pull(via)
                lap.open -= 1
                if res.body then
                    res.took = os.clock() - t
                    good = good or res
                else
                    lap.bad = res
                end
            end)
        end
        local first = (n % 2 == 1 or not send) and "get" or "send"
        local hedged = not send
        if not good then
            try(first)
        end
        while not good and lap.open > 0 do
            local spent = os.clock() - t
            if spent > 20 then
                lap.bad = { kind = "slow", msg = "Luarmor took too long" }
                break
            end
            if not hedged and spent > hedge_s then
                hedged = true
                try(first == "get" and "send" or "get")
            end
            task.wait()
        end
        if stale() then
            return
        end
        local res = good or lap.bad
        if res.body then
            local chunk, why = loadstring(res.body)
            if chunk then
                clear_run()
                fetch_s, fetched_at = res.took, os.clock()
                seen_at, phase, stage, denied = fetched_at, "boot", "Waiting for Luarmor", false
                local ok, err = pcall(function()
                    started = true
                    chunk()
                end)
                if not ok and not stale() then
                    kind, failure = "run", tostring(err)
                end
                return
            end
            good = nil
            res = { kind = "compile", msg = "Reply did not compile", raw = why }
        end
        warn("mist fetch", n, res.kind, res.raw or res.msg)
        eager = true
        denied = res.code == 403 or res.code == 429 or res.kind == "page"
        local final = res.kind == "gone" or n == tries
        if not final then
            stage = string.format("%s, try %d of %d", res.msg, n + 1, tries)
            task.wait(math.min(res.hold or 0.6 * 2 ^ (n - 1), 10) + math.random() * 0.4)
            if stale() then
                return
            end
            final = not good and offline()
        end
        if final then
            kind, failure = res.kind, res.msg
            return
        end
    end
end

local function restart()
    env.mist_ready = nil
    env.mist_progress = nil
    clear_run()
    phase, stage = "fetch", "Contacting Luarmor"
    fetch_at, seen_at = os.clock(), os.clock()
    fetch_s, fetched_at = nil, nil
    target, failure, kind, started, down, denied, pokes = 0, nil, nil, false, false, false, 0
    task.spawn(load_src)
end

local function show(row, state, msg)
    if closed then
        return
    end
    row.light.BackgroundColor3 = tones[state]
    row.value.Text = msg
end

local function diagnose(r)
    local svc, api, cdn, cf = r[1], r[2], r[3], r[4]
    local tags = {}
    for _, row in ipairs({ svc, api, cdn }) do
        if row.tag then
            tags[row.tag] = true
        end
    end
    if svc.lost and api.lost and cdn.lost and cf.lost then
        if can_resume() then
            return "No reply from any server. Mist retries on its own once your internet is back."
        end
        return "No reply from any server. Check your internet connection."
    end
    if script_at and not failed then
        return "Luarmor has answered and Mist is setting up. This step can take a while."
    end
    if not svc.lost and svc.state == "bad" then
        return "Luarmor reports it is offline. Wait, then run it again."
    end
    if not svc.lost and svc.state == "warn" then
        return "Luarmor has posted a warning, shown above."
    end
    if tags.challenge then
        return "Cloudflare is challenging this connection. Try another network or turn off your VPN."
    end
    if tags.limit then
        return "Luarmor is rate limiting this connection. Wait a minute, then run it again."
    end
    if tags.origin then
        return "Luarmor's servers are not answering Cloudflare. Wait, then run it again."
    end
    local shaky = api.lost or cdn.lost or api.state == "bad" or cdn.state == "bad"
    if not cf.lost and (cf.state == "bad" or cf.state == "warn" and shaky) then
        return "Cloudflare has an active incident, which can affect Luarmor. Wait, then run it again."
    end
    if api.lost or cdn.lost then
        return "Your network can't reach Luarmor. Try another network, or turn off any VPN or firewall."
    end
    if tags.block then
        return "Luarmor is refusing this connection. Try another network or turn off your VPN."
    end
    if shaky then
        return "Luarmor's servers are returning errors. Wait, then run it again."
    end
    local fine = cf.lost and "Luarmor looks fine" or "Luarmor and Cloudflare look fine"
    if failed then
        if kind == "gone" then
            return "This loader link no longer exists (HTTP 404). Get the latest Mist loader."
        end
        if kind == "page" then
            return "Luarmor sent a web page, not the script. Try another network or turn off your VPN."
        end
        if stats.fails > 2 then
            return "Checks look fine, yet this is failure " .. stats.fails .. " in a row. Wait a while before retrying."
        end
        return fine .. ", so the error above is the cause. Press Retry."
    end
    if tags.slow then
        return "Luarmor is reachable but answering slowly, so loading takes longer than usual."
    end
    if seen > 0 then
        return string.format("%s. This run is slower than your usual %d s.", fine, usual_s + 0.5)
    end
    return fine .. ". Mist is large, so it can still take a minute."
end

local function run_checks(panel)
    if scan.busy then
        return
    end
    scan.busy = true
    scan.runs += 1
    local first = not scan.rows
    if first then
        panel.note.Text = "Checking connection"
    end
    local rows, left = {}, #checks
    local function finish(i, state, msg, lost, tag)
        if rows[i] then
            return
        end
        rows[i] = { state = state, lost = lost, tag = tag }
        show(panel.rows[i], state, msg)
        left -= 1
        if left > 0 then
            return
        end
        scan.busy, scan.rows, scan.at = false, rows, os.clock()
        if not closed then
            panel.note.Text = diagnose(rows)
        end
    end
    for i, check in ipairs(checks) do
        if first then
            show(panel.rows[i], "pending", "checking")
        end
        task.delay(10, finish, i, "bad", "no response", true)
        task.spawn(function()
            local t = os.clock()
            local ok, state, msg, lost, tag = pcall(function()
                local res = probe(check[2])
                res.StatusCode = tonumber(res.StatusCode)
                assert(res.StatusCode > 0)
                return check[3](res, math.floor((os.clock() - t) * 1000), check[4] and not denied)
            end)
            if ok then
                finish(i, state, msg, lost, tag)
            else
                finish(i, "bad", "no response", true)
            end
        end)
    end
end

local function open_panel(ui, title, color)
    ui.panel.title.Text = title
    ui.panel.dot.BackgroundColor3 = color
    if scan.rows and os.clock() - scan.at < 20 then
        ui.panel.note.Text = diagnose(scan.rows)
    else
        run_checks(ui.panel)
    end
    play(ui.panel.frame, { Size = UDim2.new(1, -pad * 2, 0, panel_h) }, 0.55)
    play(ui.root, { Size = UDim2.fromOffset(card_w, open_h) }, 0.55)
end

local function shut_panel(ui)
    play(ui.panel.frame, { Size = UDim2.new(1, -pad * 2, 0, 0) }, 0.45)
    play(ui.root, { Size = UDim2.fromOffset(card_w, card_h) }, 0.45)
end

local function mend(ui)
    ui.status.TextColor3 = white
    ui.status.TextTransparency = soft
    ui.fill.BackgroundColor3 = white
    ui.button.Text = "Hide"
    ui.retry.Visible = false
end

local function refit(ui)
    local base = fit()
    if base == ui.base then
        return
    end
    ui.base = base
    ui.top_y = -math.floor(card_h * base / 2)
    play(ui.scale, { Scale = base }, 0.3)
    play(ui.root, { Position = UDim2.new(0.5, 0, 0.5, ui.top_y) }, 0.3)
end

local function close(ui)
    closed = true
    if env.mist_session ~= token then
        ui.blur:Destroy()
        ui.gui:Destroy()
        return
    end
    play(ui.backdrop, { BackgroundTransparency = 1 }, 0.3)
    play(ui.blur, { Size = 0 }, 0.3)
    play(ui.card, { GroupTransparency = 1 }, 0.3)
    play(ui.shadow, { GroupTransparency = 1 }, 0.3)
    play(ui.root, { Position = UDim2.new(0.5, 0, 0.5, ui.top_y + 8) }, 0.3)
    play(ui.scale, { Scale = ui.base * 0.97 }, 0.3)
    task.wait(0.35)
    ui.blur:Destroy()
    ui.gui:Destroy()
end

local function stamp(sec)
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function wait_loop(ui)
    local shown, drawn, last_pct, last_sec = 0, -1, -1, -1
    local est, eta, opened, opened_at, failed_at
    while not dismissed and env.mist_session == token do
        local dt = task.wait()
        local now = os.clock()
        if dt > 1 then
            seen_at = math.min(seen_at + dt, now)
        end
        track(now)
        local ready = env.mist_ready
        if ready == false then
            print(string.format("mist stopped %.1fs at %d%%", now - t0, math.floor(shown * 100 + 0.5)))
            return
        end
        if ready and not ready_at then
            ready_at = now
            touch(now)
        end

        if failed and (ready or not failure or seen_at > failed_at) then
            failed, failure, opened = false, nil, false
            mend(ui)
            shut_panel(ui)
        end

        if not failed then
            target = math.max(target, ready and 1 or math.min(goal(now), 0.99))
            shown += (target - shown) * (1 - math.exp(-(ready and 14 or 6) * dt))
            if math.abs(target - shown) < 0.0005 then
                shown = target
            end
            if shown ~= drawn then
                drawn = shown
                ui.fill.Size = UDim2.fromScale(shown, 1)
            end
            local pct = math.floor(shown * 100 + 0.5)
            if pct ~= last_pct then
                last_pct = pct
                ui.pct.Text = pct .. "%"
            end
            if ui.status.Text ~= stage then
                ui.status.Text = stage
            end
        end

        local sec = math.floor(now - t0)
        if sec ~= last_sec then
            last_sec = sec
            local rest = not failed and not ready and now - seen_at < limits[phase] and time_left(now)
            if rest then
                local guess = now - t0 + rest
                est = est and est + (guess - est) * 0.5 or guess
                local want = math.floor(est + 0.5)
                if not eta or math.abs(want - eta) > 1 or eta <= sec then
                    eta = math.max(want, sec + 1)
                end
                ui.clock.Text = stamp(sec) .. " / ~" .. stamp(eta)
            else
                est, eta = nil, nil
                ui.clock.Text = stamp(sec)
            end
            refit(ui)
        end

        if ready and shown > 0.99 then
            ui.fill.Size = UDim2.fromScale(1, 1)
            ui.pct.Text = "100%"
            ui.status.Text = "Ready"
            report(now)
            task.wait(0.4)
            return
        end

        if failure and not failed and not ready then
            failed, failed_at = true, now
            stats.fails += 1
            save_stats(stats)
            warn("mist load failed", failure)
            ui.status.Text = (failure:match("[^\n]+") or "Load failed"):sub(1, 140)
            ui.status.TextColor3 = red
            ui.status.TextTransparency = 0
            ui.fill.BackgroundColor3 = red
            ui.button.Text = "Close"
            ui.retry.Visible = kind ~= "gone"
            opened, opened_at = true, now
            open_panel(ui, "Couldn't load", red)
        elseif not failed then
            local quiet, cap = now - seen_at, limits[phase]
            if not opened then
                if quiet > cap then
                    opened, opened_at = true, now
                    open_panel(ui, "Taking a while", amber)
                elseif (eager or quiet > cap * 0.6) and not scan.rows then
                    run_checks(ui.panel)
                end
            elseif not ready and seen_at > opened_at and now - opened_at > 2.5 then
                opened = false
                shut_panel(ui)
            else
                local title = quiet > math.max(long_s, cap * 2) and "Still waiting" or "Taking a while"
                if ui.panel.title.Text ~= title then
                    ui.panel.title.Text = title
                end
            end
        end

        if opened and scan.rows and not scan.busy then
            if can_resume() then
                if scan.rows[2].state ~= "ok" then
                    down = true
                elseif down then
                    resumes += 1
                    restart()
                end
            end
            local due = now - scan.at > (failed and math.min(3 * 2 ^ pokes, 60) or 30)
            local stuck = can_resume() and down or not failed and now - seen_at > limits[phase]
            if due and stuck and scan.runs < 30 then
                pokes += failed and 1 or 0
                run_checks(ui.panel)
            end
        end
    end
end

local function watch()
    local stop_at = os.clock() + 300
    while env.mist_session == token and os.clock() < stop_at do
        task.wait(0.25)
        local now = os.clock()
        track(now)
        local ready = env.mist_ready
        if failure then
            warn("mist load failed", failure)
            return
        end
        if ready == false then
            return
        end
        if ready then
            ready_at = now
            touch(now)
            report(now)
            return
        end
    end
end

local function sweep(parent, name)
    for _, inst in ipairs(parent:GetChildren()) do
        if inst.Name == name then
            inst:Destroy()
        end
    end
end

task.spawn(load_src)
sweep(hui, "\0mist_loading")
sweep(lighting, "\0blur_loading")
local ui = make_ui()

ui.button.Activated:Connect(function()
    dismissed = true
end)

ui.retry.Activated:Connect(function()
    if failed and failure then
        restart()
    end
end)

task.spawn(function()
    if not pcall(load_logo, ui.logo) then
        ui.logo.Visible = false
    end
end)

local ok, err = pcall(wait_loop, ui)
if ok and dismissed and not failed and not ready_at then
    task.spawn(watch)
end
close(ui)
if not ok then
    error(err, 0)
end

--loadstring(game:HttpGet("https://files.suyo.my.id/assets/raw/mistt.lua"))()
