--==========================================================================
--  Music Lyrics works in two ways:
--    * on its own: run this file by itself (loadstring(game:HttpGet("<raw address of this file>"))() or paste it into
--      the executor). It brings its own small settings window (RightShift shows / hides it) and keeps the settings
--      in the executor's workspace folder: MusicLyrics/config.json.
--    * inside kh.lua: replace the old Music block with this file. It sees the hub's K / tbl17 and uses the hub's
--      own menu and settings; the standalone part below is skipped.
--==========================================================================
do
local K, tbl17, KQ = K, tbl17, KQ
local LPH_NO_VIRTUALIZE = LPH_NO_VIRTUALIZE or function(f) return f end
local standalone = K == nil or tbl17 == nil
local openStandaloneMenu = nil

if standalone then
    local Players = game:GetService("Players")
    local UserInputService = game:GetService("UserInputService")
    local HttpService = game:GetService("HttpService")
    local genv = (getgenv and getgenv()) or _G

    --  one copy at a time: a second run takes the first one down
    if type(genv.MusicLyricsStandalone) == "table" and type(genv.MusicLyricsStandalone.Unload) == "function" then
        pcall(genv.MusicLyricsStandalone.Unload)
    end
    local cleanups, tracked = {}, {}
    local unloaded = false
    local function unload()
        if unloaded then return end
        unloaded = true
        for i = #cleanups, 1, -1 do pcall(cleanups[i]) end
        for _, conn in tracked do pcall(function() conn:Disconnect() end) end
        genv.MusicLyricsStandalone = nil
    end
    genv.MusicLyricsStandalone = { Unload = unload }

    KQ = genv.MusicLyricsDebug and print or function() end

    --  the few things of the hub this module uses -----------------------------------------------------------------------
    K = { MenuOpen = false }
    function K.fn(name)
        if name == "request" or name == "http_request" then
            return genv.request or genv.http_request or (syn and syn.request) or request or http_request
        end
        local v = genv[name]
        if v == nil then v = _G[name] end
        return v
    end
    function K.track(conn)
        tracked[#tracked + 1] = conn
        return conn
    end
    function K.onUnload(fn)
        cleanups[#cleanups + 1] = fn
    end
    function K.Log() end
    function K.hudParent()
        local gethui_ = genv.gethui
        if gethui_ then
            local ok, h = pcall(gethui_)
            if ok and h then return h end
        end
        local ok, core = pcall(function() return game:GetService("CoreGui") end)
        if ok and core then return core end
        return Players.LocalPlayer:WaitForChild("PlayerGui")
    end
    --  dragging a HUD panel (the player card): a UIDragDetector, only while the settings window is open (the mouse
    --  is free then). On release the position goes to onDrop(px, py), in percent of the screen.
    function K.MakeHudDraggable(root, onDrop)
        local state = { dragging = false }
        local ok, detector = pcall(Instance.new, "UIDragDetector")
        if not ok or detector == nil then return state end
        detector.DragStyle = Enum.UIDragDetectorDragStyle.TranslatePlane
        detector.ResponseStyle = Enum.UIDragDetectorResponseStyle.CustomOffset
        detector.Enabled = false
        detector.Parent = root
        local function clamp()
            local camera = workspace.CurrentCamera
            if camera == nil then return end
            local viewport = camera.ViewportSize
            local pos, size = root.AbsolutePosition, root.AbsoluteSize
            local dx, dy = 0, 0
            if pos.X < 0 then dx = -pos.X elseif pos.X + size.X > viewport.X then dx = viewport.X - pos.X - size.X end
            if pos.Y < 0 then dy = -pos.Y elseif pos.Y + size.Y > viewport.Y then dy = viewport.Y - pos.Y - size.Y end
            if dx ~= 0 or dy ~= 0 then root.Position = root.Position + UDim2.fromOffset(dx, dy) end
        end
        local start
        K.track(detector.DragStart:Connect(function()
            start = root.Position
            state.dragging = true
        end))
        K.track(detector.DragContinue:Connect(function()
            if start == nil then return end
            local d = detector.DragUDim2
            root.Position = UDim2.new(start.X.Scale, start.X.Offset + d.X.Offset, start.Y.Scale, start.Y.Offset + d.Y.Offset)
            clamp()
        end))
        K.track(detector.DragEnd:Connect(function()
            start = nil
            clamp()
            local camera = workspace.CurrentCamera
            if camera ~= nil then
                local viewport = camera.ViewportSize
                local p = root.Position
                local px = math.floor((p.X.Scale * viewport.X + p.X.Offset) / viewport.X * 1000 + 0.5) / 10
                local py = math.floor((p.Y.Scale * viewport.Y + p.Y.Offset) / viewport.Y * 1000 + 0.5) / 10
                px, py = math.clamp(px, 0, 100), math.clamp(py, 0, 100)
                root.Position = UDim2.fromScale(px / 100, py / 100)
                if onDrop ~= nil then pcall(onDrop, px, py) end
            end
            state.dragging = false
        end))
        K.track(game:GetService("RunService").Heartbeat:Connect(LPH_NO_VIRTUALIZE(function()
            local want = K.MenuOpen == true
            if detector.Enabled ~= want then detector.Enabled = want end
        end)))
        return state
    end

    --  settings: the same table the module reads (config.Data.MusicLyrics), kept in MusicLyrics/config.json ------------
    local FILE_DIR, FILE = "MusicLyrics", "MusicLyrics/config.json"
    local defaults = {
        Enabled = true, Hud = true, HudStyle = "Card", Cover = true, CoverColor = true, Lyrics3D = true,
        Translation = false, Rainbow = false, Follow = true, Glow = true, NeonGlow = false, WallMount = false,
        FloorReflection = false, ReflectionStrength = 35, ReflectionHeight = 1.5, NeonLevel = 1.2, LyricsBloom = true,
        Opacity = 100, BloomLevel = 0.7, BloomThreshold = 0.95, Wiggle = true, WordPop = true, Fallback = true,
        Spread = 20, Distance = 14, OffsetX = 0, OffsetY = -2.5, Size = 100, Offset = 0, Scale = 100, PosX = 2,
        PosY = 40, IslandY = 10, OverEnemies = false, EnemyRange = 150, EnemyHeight = 2.5, EnemySize = 100,
        EnemyGlow = 3, Color = Color3.fromRGB(30, 215, 96),
    }
    local data = {}
    for key, value in defaults do data[key] = value end
    local isfile_, readfile_, writefile_ = genv.isfile, genv.readfile, genv.writefile
    local makefolder_, isfolder_ = genv.makefolder, genv.isfolder
    if isfile_ and readfile_ and isfile_(FILE) then
        local ok, saved = pcall(function() return HttpService:JSONDecode(readfile_(FILE)) end)
        if ok and type(saved) == "table" then
            for key, value in saved do
                if defaults[key] ~= nil then
                    if key == "Color" then
                        if type(value) == "table" then data.Color = Color3.fromRGB(value[1] or 30, value[2] or 215, value[3] or 96) end
                    elseif type(value) == type(defaults[key]) then
                        data[key] = value
                    end
                end
            end
        end
    end
    local saveQueued = false
    local function save()
        if saveQueued or writefile_ == nil then return end
        saveQueued = true
        task.delay(0.6, function()
            saveQueued = false
            local out = {}
            for key, value in data do out[key] = value end
            local c = data.Color
            out.Color = { math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5) }
            pcall(function()
                if makefolder_ and isfolder_ and not isfolder_(FILE_DIR) then makefolder_(FILE_DIR) end
                writefile_(FILE, HttpService:JSONEncode(out))
            end)
        end)
    end
    local config = { Data = { MusicLyrics = data } }
    function config:Set(path, value)
        local group = self.Data[path[1]]
        if type(group) == "table" then
            group[path[2]] = value
            save()
        end
    end
    tbl17 = { bG = function() return config end }

    --  the settings window: it gives the module the grid it expects (AddSection / AddToggle / AddSlider /
    --  AddDropdown / AddColor), so the module's own menu page is built unchanged ------------------------------------------
    openStandaloneMenu = function()
        local BG, PANEL, LINE = Color3.fromRGB(20, 20, 26), Color3.fromRGB(32, 32, 40), Color3.fromRGB(58, 58, 70)
        local TEXT, GREY = Color3.fromRGB(235, 235, 240), Color3.fromRGB(150, 150, 160)
        local FONT, FONT_BOLD = Enum.Font.GothamMedium, Enum.Font.GothamBold
        local PALETTE = {
            Color3.fromRGB(30, 215, 96), Color3.fromRGB(0, 190, 255), Color3.fromRGB(90, 110, 255),
            Color3.fromRGB(170, 90, 255), Color3.fromRGB(255, 90, 200), Color3.fromRGB(255, 80, 80),
            Color3.fromRGB(255, 150, 40), Color3.fromRGB(255, 220, 60), Color3.fromRGB(235, 235, 240),
        }
        local function create(class, props)
            local obj = Instance.new(class)
            local parent
            for key, value in props do
                if key == "Parent" then parent = value else obj[key] = value end
            end
            obj.Parent = parent
            return obj
        end
        local function accent() return data.Color end

        local gui = create("ScreenGui", {
            Name = HttpService:GenerateGUID(false), ResetOnSpawn = false, IgnoreGuiInset = true,
            DisplayOrder = 86, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = K.hudParent(),
        })
        K.onUnload(function() pcall(function() gui:Destroy() end) end)
        local win = create("Frame", {
            BackgroundColor3 = BG, BorderSizePixel = 0, Active = true,
            Position = UDim2.fromOffset(24, 70), Size = UDim2.fromOffset(380, 520), Parent = gui,
        })
        create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = win })
        create("UIStroke", { Color = LINE, Thickness = 1, Parent = win })
        --  frees the mouse while the window is open (and the hub's HUD panels can be dragged)
        create("TextButton", { Modal = true, BackgroundTransparency = 1, Text = "", Size = UDim2.fromOffset(0, 0), Parent = win })

        local title = create("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 36),
            Font = FONT_BOLD, Text = "Music Lyrics", TextSize = 16, TextColor3 = TEXT,
            TextXAlignment = Enum.TextXAlignment.Left, Active = true, Parent = win,
        })
        create("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -28, 0, 36),
            Font = FONT, Text = "RightShift: show / hide", TextSize = 11, TextColor3 = GREY,
            TextXAlignment = Enum.TextXAlignment.Right, Parent = win,
        })
        --  move the window by its title
        local dragging, dragStart, winStart = false, nil, nil
        K.track(title.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging, dragStart, winStart = true, input.Position, win.Position
            end
        end))
        K.track(UserInputService.InputChanged:Connect(function(input)
            if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local d = input.Position - dragStart
                win.Position = UDim2.new(winStart.X.Scale, winStart.X.Offset + d.X, winStart.Y.Scale, winStart.Y.Offset + d.Y)
            end
        end))
        K.track(UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                dragging = false
            end
        end))

        local scroll = create("ScrollingFrame", {
            BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 38), Size = UDim2.new(1, -16, 1, -80),
            CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4,
            ScrollBarImageColor3 = LINE, Parent = win,
        })
        create("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = scroll })
        create("UIPadding", { PaddingRight = UDim.new(0, 6), Parent = scroll })
        local footer = create("TextLabel", {
            BackgroundTransparency = 1, Position = UDim2.new(0, 14, 1, -40), Size = UDim2.new(1, -28, 0, 34),
            Font = FONT, Text = "", TextSize = 11, TextColor3 = GREY, TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Parent = win,
        })

        local order = 0
        local function nextOrder()
            order += 1
            return order
        end
        local function newRow(height, info)
            local r = create("Frame", {
                BackgroundColor3 = PANEL, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, height),
                LayoutOrder = nextOrder(), Parent = scroll,
            })
            create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = r })
            if info and info.Tooltip then
                r.MouseEnter:Connect(function() footer.Text = info.Tooltip end)
                r.MouseLeave:Connect(function() if footer.Text == info.Tooltip then footer.Text = "" end end)
            end
            return r
        end
        local function rowLabel(r, text, width)
            return create("TextLabel", {
                BackgroundTransparency = 1, Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, width or -70, 1, 0),
                Font = FONT, Text = text or "", TextSize = 13, TextColor3 = TEXT, TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left, Parent = r,
            })
        end
        local function cfgGet(c) return data[c[2]] end
        local function cfgSet(c, v) config:Set(c, v) end
        local function isClick(input)
            return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
        end

        local grid = {}
        function grid:AddSection(info)
            create("TextLabel", {
                BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), Font = FONT_BOLD,
                Text = string.upper(info.Title or ""), TextSize = 12, TextColor3 = accent(),
                TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder(), Parent = scroll,
            })
            local section = {}

            function section:AddToggle(opt)
                local r = newRow(34, opt)
                rowLabel(r, opt.Label, -110)
                local track = create("Frame", {
                    BackgroundColor3 = LINE, BorderSizePixel = 0, AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(38, 20), Parent = r,
                })
                create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = track })
                local knob = create("Frame", {
                    BackgroundColor3 = TEXT, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.fromOffset(3, 10), Size = UDim2.fromOffset(14, 14), Parent = track,
                })
                create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = knob })
                local function refresh()
                    local on = cfgGet(opt.Config) == true
                    track.BackgroundColor3 = on and accent() or LINE
                    knob.Position = UDim2.fromOffset(on and 21 or 3, 10)
                end
                refresh()
                local hit = create("TextButton", { BackgroundTransparency = 1, Text = "", Size = UDim2.fromScale(1, 1), ZIndex = 1, Parent = r })
                hit.MouseButton1Click:Connect(function()
                    cfgSet(opt.Config, not (cfgGet(opt.Config) == true))
                    refresh()
                end)
                return { Row = r }
            end

            function section:AddColor(opt)
                local r = opt.Row or newRow(34, opt)
                local swatch = create("TextButton", {
                    BackgroundColor3 = accent(), BorderSizePixel = 0, Text = "", AutoButtonColor = false,
                    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -60, 0.5, 0), Size = UDim2.fromOffset(22, 22),
                    ZIndex = 3, Parent = r,
                })
                create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = swatch })
                swatch.MouseButton1Click:Connect(function()
                    local current, index = cfgGet(opt.Config), 0
                    for i, c in PALETTE do
                        if math.abs(c.R - current.R) + math.abs(c.G - current.G) + math.abs(c.B - current.B) < 0.02 then index = i end
                    end
                    local nextColor = PALETTE[index % #PALETTE + 1]
                    cfgSet(opt.Config, nextColor)
                    swatch.BackgroundColor3 = nextColor
                end)
                return { Row = r }
            end

            function section:AddSlider(opt)
                local r = newRow(48, opt)
                local min, max, step = opt.Min or 0, opt.Max or 100, opt.Step or 1
                rowLabel(r, opt.Label, -100).Position = UDim2.fromOffset(12, 4)
                local valueLabel = create("TextLabel", {
                    BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 4),
                    Size = UDim2.fromOffset(80, 20), Font = FONT_BOLD, Text = "", TextSize = 12, TextColor3 = TEXT,
                    TextXAlignment = Enum.TextXAlignment.Right, Parent = r,
                })
                local bar = create("Frame", {
                    BackgroundColor3 = LINE, BorderSizePixel = 0, Position = UDim2.new(0, 12, 0, 32), Size = UDim2.new(1, -24, 0, 6), Parent = r,
                })
                create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = bar })
                local fill = create("Frame", { BackgroundColor3 = accent(), BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = bar })
                create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = fill })
                local function show(v)
                    local alpha = max > min and math.clamp((v - min) / (max - min), 0, 1) or 0
                    fill.Size = UDim2.fromScale(alpha, 1)
                    fill.BackgroundColor3 = accent()
                    valueLabel.Text = step >= 1 and string.format("%d", math.floor(v + 0.5))
                        or (step >= 0.1 and string.format("%.1f", v) or string.format("%.2f", v))
                end
                show(tonumber(cfgGet(opt.Config)) or min)
                local hit = create("TextButton", {
                    BackgroundTransparency = 1, Text = "", Position = UDim2.new(0, 6, 0, 24), Size = UDim2.new(1, -12, 0, 22), Parent = r,
                })
                local function setFromX(x)
                    local w = bar.AbsoluteSize.X
                    if w <= 0 then return end
                    local alpha = math.clamp((x - bar.AbsolutePosition.X) / w, 0, 1)
                    local v = min + alpha * (max - min)
                    v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
                    v = tonumber(string.format("%.4f", v)) or v
                    cfgSet(opt.Config, v)
                    show(v)
                end
                local active = false
                K.track(hit.InputBegan:Connect(function(input)
                    if isClick(input) then
                        active = true
                        setFromX(input.Position.X)
                    end
                end))
                K.track(UserInputService.InputChanged:Connect(function(input)
                    if active and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                        setFromX(input.Position.X)
                    end
                end))
                K.track(UserInputService.InputEnded:Connect(function(input)
                    if isClick(input) then active = false end
                end))
                return { Row = r }
            end

            function section:AddDropdown(opt)
                local r = newRow(34, opt)
                rowLabel(r, opt.Label, -140)
                local options = opt.Options or {}
                local button = create("TextButton", {
                    BackgroundColor3 = LINE, BorderSizePixel = 0, AutoButtonColor = false, AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(110, 24), Font = FONT_BOLD,
                    Text = tostring(cfgGet(opt.Config) or options[1] or ""), TextSize = 12, TextColor3 = TEXT, Parent = r,
                })
                create("UICorner", { CornerRadius = UDim.new(0, 5), Parent = button })
                button.MouseButton1Click:Connect(function()
                    local index = 0
                    for i, o in options do
                        if o == cfgGet(opt.Config) then index = i end
                    end
                    local nextOption = options[index % #options + 1]
                    cfgSet(opt.Config, nextOption)
                    button.Text = tostring(nextOption)
                end)
                return { Row = r }
            end

            return section
        end

        local function setOpen(open)
            K.MenuOpen = open
            gui.Enabled = open
        end
        K.track(UserInputService.InputBegan:Connect(function(input)
            if input.KeyCode == Enum.KeyCode.RightShift and UserInputService:GetFocusedTextBox() == nil then
                setOpen(not K.MenuOpen)
            end
        end))
        local ok, err = pcall(K.BuildMusicPage, grid)
        if not ok then
            warn("[Music Lyrics] the settings window could not be built: " .. tostring(err))
        end
        footer.Text = "Settings are saved in MusicLyrics/config.json"
        setOpen(true)
    end
end

--==========================================================================
--  Music Lyrics: a "now playing" HUD and 3D lyrics floating in the world.
--
--  The song comes from the Now Playing program (NowPlaying.exe next to this script, or the original
--  github.com/Widdit/now-playing-service). It reads Spotify (and most other players) through the Windows media
--  session (SMTC) and serves it on http://127.0.0.1:9863 :
--      GET /api/query           -> { player = { hasSong, isPaused, ... }, track = { title, author, album, duration } }
--      GET /api/query/progress  -> { progress = <milliseconds> }
--      GET /api/lyric           -> { hasLyric, lrc, hasTranslatedLyric, translatedLyric, ... }
--      GET /api/cover           -> the cover picture
--  Start it on the PC and play a song; this script only talks to it. getgenv().KiciaMusicHost replaces the address
--  (for example "http://192.168.1.5:9863"). With "Online Lyric Sources" on, LRCLIB (lrclib.net), NetEase and QQ Music
--  are searched by title / artist at the same time as the program, and the best match wins: every candidate is scored
--  by title, artist and length (and a bonus for a translation / word times); a better one that arrives later replaces
--  the one in use.
--
--  The 3D lyrics follow NeoRaven's WorldLyrics: every line is a block of single glyphs floating in front of the
--  camera. The glyphs appear one after the other (smooth fade, a small rise and a pop), wiggle at 8 fps, glow, turn
--  from dim to bright as they are sung, can be rainbow, and each new line shows up at a random spread around the
--  view; the old line fades out where it was. The translation sits under the line.
--  Settings: config.Data.MusicLyrics, menu: Visuals > Player ESP > Music Lyrics.
--==========================================================================
do -- MUS
    --  This file replaces the Music block of a kh.lua that already has the module in it. Settings added since the
    --  first version have no default there, so they are filled in here (only the ones that are missing; the saved
    --  values and the other defaults are left alone). Runs before the menu is built and again when the player starts.
    local function ensureDefaults()
        pcall(function()
            local data = tbl17.bG().Data
            local group = data ~= nil and data.MusicLyrics or nil
            if type(group) ~= "table" then return end
            for key, value in {
                Opacity = 100, FloorReflection = false, ReflectionStrength = 35, ReflectionHeight = 1.5,
                OverEnemies = false, EnemyRange = 150, EnemyHeight = 2.5, EnemySize = 100, EnemyGlow = 3,
            } do
                if group[key] == nil then group[key] = value end
            end
        end)
    end
    ensureDefaults()

    --  The menu page (Visuals > Music): K.BuildMusicPage(grid) is called where the Visuals pages are created.
    K.BuildMusicPage = function(grid)
        ensureDefaults()
        local function M(...) return { "MusicLyrics", ... } end

        local player = grid:AddSection({ Title = "Music Player", Side = "left" })
        local on = player:AddToggle({ Label = "Music Lyrics", Tooltip = "Shows the song you are playing (Spotify and most players) and its lyrics. Needs NowPlaying.exe (or Now Playing) running on this PC; it is read from 127.0.0.1:9863.", Config = M("Enabled") })
        player:AddColor({ Row = on.Row, Config = M("Color") })
        player:AddDropdown({ Label = "Player Style", Options = { "Card", "Island" }, Config = M("HudStyle") })
        player:AddToggle({ Label = "Player HUD", Tooltip = "Cover, title, artist, progress and the current line. Drag the card while the menu is open.", Config = M("Hud") })
        player:AddToggle({ Label = "Cover Art", Tooltip = "The album cover (read from the Now Playing program)", Config = M("Cover") })
        player:AddToggle({ Label = "Cover Color", Tooltip = "The player and the lyrics take the main color of the cover", Config = M("CoverColor") })
        player:AddSlider({ Label = "HUD Scale (%)", Min = 50, Max = 200, Config = M("Scale") })
        player:AddSlider({ Label = "HUD Position X (%)", Min = 0, Max = 100, Config = M("PosX") })
        player:AddSlider({ Label = "HUD Position Y (%)", Min = 0, Max = 100, Config = M("PosY") })
        player:AddSlider({ Label = "Island Top (px)", Min = 0, Max = 300, Config = M("IslandY") })

        local lyrics = grid:AddSection({ Title = "3D Lyrics", Side = "right" })
        lyrics:AddToggle({ Label = "3D Lyrics", Tooltip = "The current line floats in front of the camera, glyph by glyph, and fills while it is sung", Config = M("Lyrics3D") })
        lyrics:AddSlider({ Label = "Spread Angle (deg)", Min = 0, Max = 60, Config = M("Spread") })
        lyrics:AddToggle({ Label = "Glow", Tooltip = "Brighter glow where it is being sung", Config = M("Glow") })
        lyrics:AddSlider({ Label = "Lyrics Opacity (%)", Min = 10, Max = 100, Step = 5, Config = M("Opacity") })
        lyrics:AddToggle({ Label = "Stick To Walls", Tooltip = "The line is pasted on the wall in front of you (facing out of it; the farther the wall, the smaller it looks) instead of floating in front of the camera; with no wall in range it floats as usual", Config = M("WallMount") })
        lyrics:AddToggle({ Label = "Floor Reflection", Tooltip = "The line is mirrored in the floor under it, fading the higher it floats (the floor is found below the line)", Config = M("FloorReflection") })
        lyrics:AddSlider({ Label = "Reflection Strength (%)", Min = 5, Max = 100, Step = 5, Config = M("ReflectionStrength") })
        lyrics:AddSlider({ Label = "Reflection Height", Tooltip = "With Floor Reflection on, the line floats at least this many studs above the floor (so the mirror image has room under it)", Min = 0, Max = 8, Step = 0.25, Config = M("ReflectionHeight") })
        lyrics:AddToggle({ Label = "Neon Glow", Tooltip = "The lyrics shine like a neon sign: a white-hot core in a black outline (works without Glow; Bloom / Future lighting makes it brighter)", Config = M("NeonGlow") })
        lyrics:AddSlider({ Label = "Neon Intensity", Min = 1, Max = 12, Step = 0.5, Config = M("NeonLevel") })
        lyrics:AddToggle({ Label = "Lyrics Bloom", Tooltip = "A bloom of its own for the neon lyrics (with Neon Glow): only pixels brighter than the threshold glow, so the scene stays sharp; it is separate from the hub's Bloom", Config = M("LyricsBloom") })
        lyrics:AddSlider({ Label = "Bloom Strength", Min = 0.1, Max = 3, Step = 0.1, Config = M("BloomLevel") })
        lyrics:AddSlider({ Label = "Bloom Threshold", Min = 0.5, Max = 3, Step = 0.05, Config = M("BloomThreshold") })
        lyrics:AddToggle({ Label = "Wiggle", Tooltip = "Hand-drawn wiggle, glyph by glyph at a low rate", Config = M("Wiggle") })
        lyrics:AddToggle({ Label = "Word Pop", Tooltip = "Each glyph pops as it appears", Config = M("WordPop") })
        lyrics:AddToggle({ Label = "Rainbow", Tooltip = "The glyphs that were sung turn into a rainbow gradient", Config = M("Rainbow") })
        lyrics:AddToggle({ Label = "Translation", Tooltip = "Off: only the original lyrics are shown", Config = M("Translation") })
        lyrics:AddToggle({ Label = "Follow View", Tooltip = "Off: the line stays where it appeared", Config = M("Follow") })
        lyrics:AddSlider({ Label = "Distance", Min = 4, Max = 40, Config = M("Distance") })
        lyrics:AddSlider({ Label = "Offset X", Min = -10, Max = 10, Step = 0.1, Config = M("OffsetX") })
        lyrics:AddSlider({ Label = "Offset Y", Min = -10, Max = 10, Step = 0.1, Config = M("OffsetY") })
        lyrics:AddSlider({ Label = "Lyric Size (%)", Min = 30, Max = 300, Config = M("Size") })

        local source = grid:AddSection({ Title = "Lyrics Source", Side = "left" })
        source:AddToggle({ Label = "Online Lyric Sources", Tooltip = "Search lrclib.net, NetEase and QQ Music at the same time as the program and use the best match (title, artist, length, translation)", Config = M("Fallback") })
        source:AddSlider({ Label = "Lyric Offset (ms)", Min = -3000, Max = 3000, Config = M("Offset") })

        local over = grid:AddSection({ Title = "Lyrics Over Enemies", Side = "left" })
        over:AddToggle({ Label = "Lyrics Over Enemies", Tooltip = "The line being sung floats above the head of every living enemy of your round (needs Music Lyrics on and a song playing). Turn 3D Lyrics off to see only these.", Config = M("OverEnemies") })
        over:AddSlider({ Label = "Over-Head Range (studs)", Min = 20, Max = 500, Step = 5, Config = M("EnemyRange") })
        over:AddSlider({ Label = "Over-Head Height", Min = 0, Max = 8, Step = 0.5, Config = M("EnemyHeight") })
        over:AddSlider({ Label = "Over-Head Size (%)", Min = 30, Max = 250, Step = 5, Config = M("EnemySize") })
        over:AddSlider({ Label = "Over-Head Glow", Tooltip = "How bright the lyrics over the enemies are with Neon Glow on: the higher, the more they bloom (too high and the letters wash out to white)", Min = 1, Max = 12, Step = 0.5, Config = M("EnemyGlow") })
    end

    local started = false
    K.StartMusic = function()
        if started then return end
        started = true
        ensureDefaults()

        local RunService = game:GetService("RunService")
        local HttpService = game:GetService("HttpService")
        local TextService = game:GetService("TextService")
        local config = tbl17.bG()

        local HOST = (getgenv and getgenv().KiciaMusicHost) or "http://127.0.0.1:9863"
        local httpRequest = K.fn("request") or K.fn("http_request") or (syn and syn.request) or request or http_request

        local WHITE = Color3.fromRGB(235, 235, 240)
        local GREY = Color3.fromRGB(150, 150, 160)
        local BG = Color3.fromRGB(16, 16, 20)
        local LINE = Color3.fromRGB(48, 48, 56)
        local FONT = Enum.Font.GothamMedium
        local FONT_BOLD = Enum.Font.GothamBold

        --  settings ------------------------------------------------------------------------------------------------
        local function settings()
            local s = config.Data and config.Data.MusicLyrics
            return type(s) == "table" and s or nil
        end
        local state -- the shared state, filled in just below (accentColor reads it)
        local themeColor = nil -- the colour in use (follows the cover colour smoothly)
        local function accentColor(s, dt)
            local base = (s and typeof(s.Color) == "Color3") and s.Color or Color3.fromRGB(30, 215, 96)
            local want = base
            --  cover colour: used when the cover has a real colour; a white / grey / black cover keeps the chosen one,
            --  and a dark colour is lifted so the text stays readable over the world
            local c = state.coverColor
            if s and s.CoverColor ~= false and c ~= nil then
                local h, sat, v = c:ToHSV()
                if sat >= 0.14 and v >= 0.12 then
                    want = Color3.fromHSV(h, math.max(sat, 0.35), math.max(v, 0.78))
                end
            end
            if themeColor == nil then themeColor = want
            else themeColor = themeColor:Lerp(want, 1 - math.exp(-(dt or 0.016) / 0.35)) end
            return themeColor
        end

        --  state shared by the poll thread and the renderer -----------------------------------------------------------
        state = {
            online = false,
            hasSong = false,
            paused = true,
            title = "",
            artist = "",
            album = "",
            duration = 0,      -- seconds
            key = "",
            posMs = 0,
            posAt = os.clock(),
            lyrics = nil,      -- { { t = ms, text = "", tr = "" }, ... } sorted by t
            lyricsState = "none", -- "none" | "loading" | "ready" | "missing"
            cover = nil,       -- asset url of the cover picture (getcustomasset), for state.coverKey
            coverKey = "",
            status = "Waiting for the Now Playing service",
        }
        local alive = true

        --  http ----------------------------------------------------------------------------------------------------
        --  Some executors decode the response body as Latin-1 and encode it again as UTF-8, so every byte of a Chinese
        --  character comes back as its own character (the lyrics then show as "æ³å¦³ç..."). Undo that: when every
        --  character of the body is below U+0100 and the bytes they stand for are valid UTF-8 (or the body is a
        --  picture, which has to be exact), use those bytes. Correct text (any character above U+00FF, or plain
        --  ASCII) is left alone.
        local function fixBody(body, binary)
            if not string.find(body, "[\194\195]") or not utf8.len(body) then return body end
            local chars, n = {}, 0
            for _, cp in utf8.codes(body) do
                if cp > 255 then return body end
                n += 1
                chars[n] = string.char(cp)
            end
            local fixed = table.concat(chars)
            if binary or utf8.len(fixed) then return fixed end
            return body
        end
        local function httpGet(url, binary, headers)
            if type(httpRequest) ~= "function" then return nil, "this executor has no request()" end
            local ok, res = pcall(httpRequest, { Url = url, Method = "GET", Headers = headers })
            if not ok or type(res) ~= "table" then return nil, tostring(res) end
            if res.StatusCode ~= 200 or type(res.Body) ~= "string" then return nil, "HTTP " .. tostring(res.StatusCode) end
            return fixBody(res.Body, binary)
        end
        local function getJson(url, headers)
            local body, err = httpGet(url, false, headers)
            if not body then return nil, err end
            local ok, data = pcall(HttpService.JSONDecode, HttpService, body)
            if not ok or type(data) ~= "table" then return nil, "bad json" end
            return data
        end

        --  LRC -----------------------------------------------------------------------------------------------------
        --  "[01:23.45]text", several tags per line, optional <mm:ss.xx> word tags (dropped), [ar:..] tags ignored
        local function parseLrc(text)
            local out = {}
            if type(text) ~= "string" or text == "" then return out end
            for rawLine in string.gmatch(string.gsub(text, "\r", ""), "[^\n]+") do
                local times = {}
                local rest = rawLine
                while true do
                    local mm, ss, frac, after = string.match(rest, "^%s*%[(%d+):(%d+)[%.:]?(%d*)%](.*)$")
                    if not mm then break end
                    local ms = tonumber(mm) * 60000 + tonumber(ss) * 1000
                    if frac ~= "" then
                        local f = tonumber(frac) or 0
                        if #frac == 1 then f = f * 100 elseif #frac == 2 then f = f * 10 elseif #frac > 3 then f = f / 10 ^ (#frac - 3) end
                        ms += math.floor(f)
                    end
                    table.insert(times, ms)
                    rest = after
                end
                if #times > 0 then
                    rest = string.gsub(rest, "<%d+:%d+[%.:]?%d*>", "")
                    rest = string.match(rest, "^%s*(.-)%s*$") or ""
                    for _, t in times do table.insert(out, { t = t, text = rest }) end
                end
            end
            table.sort(out, function(a, b) return a.t < b.t end)
            return out
        end
        --  lines with word times, from the program's "lines" list: { t, e, text, words = { { t, text } } }.
        --  Each word gets its end (the start of the next word, or the end of the line) and its length in glyphs.
        local function linesFromWords(list)
            local out = {}
            for _, raw in list do
                if type(raw) == "table" and type(raw.text) == "string" and tonumber(raw.t) then
                    local line = { t = tonumber(raw.t), e = tonumber(raw.e) or 0, text = raw.text, words = {} }
                    if type(raw.words) == "table" then
                        for _, w in raw.words do
                            if type(w) == "table" and type(w.text) == "string" and tonumber(w.t) then
                                table.insert(line.words, { t = tonumber(w.t), text = w.text })
                            end
                        end
                    end
                    table.insert(out, line)
                end
            end
            table.sort(out, function(a, b) return a.t < b.t end)
            for i, line in out do
                local nextT = out[i + 1] and out[i + 1].t or line.t + 5000
                if line.e <= line.t then line.e = nextT end
                for j, w in line.words do
                    w.e = line.words[j + 1] and line.words[j + 1].t or line.e
                    if w.e <= w.t then w.e = w.t + 200 end
                    local trimmed = string.match(w.text, "^%s*(.-)%s*$") or ""
                    w.n = math.max(utf8.len(trimmed) or #trimmed, 1)
                end
                if #line.words == 0 then line.words = nil end
            end
            return out
        end
        local function buildLyrics(lrc, translated, wordLines)
            local lines = (type(wordLines) == "table" and #wordLines > 0) and linesFromWords(wordLines) or parseLrc(lrc)
            if #lines == 0 then return nil end
            local tr = parseLrc(translated)
            if #tr > 0 then
                local j = 1
                for _, line in lines do
                    while j < #tr and tr[j].t < line.t - 60 do j += 1 end
                    if tr[j] and math.abs(tr[j].t - line.t) <= 60 and tr[j].text ~= "" and tr[j].text ~= line.text then
                        line.tr = tr[j].text
                    end
                end
            end
            return lines
        end

        --  several lyric sources at once, the best match wins ------------------------------------------------------
        local function normText(text)
            text = string.lower(tostring(text or ""))
            local plain = string.gsub(text, "[%s%p]", "")
            local stripped = string.gsub(text, "%b()", "")
            stripped = string.gsub(stripped, "%b[]", "")
            stripped = string.gsub(stripped, "\239\188\136.-\239\188\137", "") -- full-width ( ... )
            stripped = string.gsub(stripped, "[%s%p]", "")
            return stripped ~= "" and stripped or plain
        end
        local function codepoints(text)
            local out = {}
            if utf8.len(text) then
                for _, cp in utf8.codes(text) do out[#out + 1] = cp end
            else
                for i = 1, #text do out[#out + 1] = string.byte(text, i) end
            end
            return out
        end
        --  0..1: 1 = the same text; one inside the other counts a lot (more for artists: "A" / "A, B"); otherwise a
        --  bigram overlap
        local function similarity(x, y, artists)
            x, y = normText(x), normText(y)
            if x == "" or y == "" then return 0 end
            if x == y then return 1 end
            if string.find(x, y, 1, true) or string.find(y, x, 1, true) then
                if artists then return 0.9 end
                return 0.5 + 0.45 * math.min(#x, #y) / math.max(#x, #y)
            end
            local cx, cy = codepoints(x), codepoints(y)
            if #cx < 2 or #cy < 2 then return 0 end
            local grams = {}
            for i = 1, #cx - 1 do
                local k = cx[i] * 1114112 + cx[i + 1]
                grams[k] = (grams[k] or 0) + 1
            end
            local hit = 0
            for i = 1, #cy - 1 do
                local k = cy[i] * 1114112 + cy[i + 1]
                if (grams[k] or 0) > 0 then
                    grams[k] -= 1
                    hit += 1
                end
            end
            return 2 * hit / (#cx + #cy - 2)
        end
        --  how well a candidate { title, artist, dur (seconds) } fits the song: 0..100 (title 50, artist 30, length 20)
        local function baseScore(c, title, artist, duration)
            local ts = similarity(c.title, title, false)
            local as = ((c.artist == nil or c.artist == "" or artist == "") and 0.6) or similarity(c.artist, artist, true)
            local ds = 0.5
            if c.dur ~= nil and c.dur > 0 and duration > 0 then
                local diff = math.abs(c.dur - duration)
                ds = (diff <= 2 and 1) or (diff <= 5 and 0.7) or (diff <= 10 and 0.3) or 0
            end
            return ts * 50 + as * 30 + ds * 20, ts
        end
        local PLACEHOLDERS = { "暂无歌词", "暫無歌詞", "纯音乐", "純音樂", "没有填词", "沒有填詞", "请欣赏", "請欣賞", "歌词获取失败", "no lyrics" }
        local function usable(lines)
            if lines == nil or #lines < 2 then return false end
            if #lines <= 4 then
                for i = 1, #lines do
                    local low = string.lower(lines[i].text or "")
                    for _, mark in PLACEHOLDERS do
                        if string.find(low, mark, 1, true) then return false end
                    end
                end
            end
            return true
        end
        local function unescapeHtml(text)
            text = string.gsub(text, "&apos;", "'")
            text = string.gsub(text, "&quot;", '"')
            text = string.gsub(text, "&lt;", "<")
            text = string.gsub(text, "&gt;", ">")
            text = string.gsub(text, "&amp;", "&")
            return text
        end

        local function fetchLyrics(key, title, artist, duration)
            state.lyricsState = "loading"
            state.lyrics = nil
            state.lyricsSource = nil
            local best = nil
            local pending = 0
            local function wanted() return alive and state.key == key end
            --  a candidate { src, title, artist, dur, lrc, tr, wordLines }: score it, keep it when it beats the one in use
            local function offer(c)
                if not wanted() then return end
                local lines = buildLyrics(c.lrc, c.tr or "", c.wordLines)
                if not usable(lines) then return end
                local score, ts = baseScore(c, title, artist, duration)
                local last = lines[#lines]
                if duration > 0 and last ~= nil and last.t / 1000 > duration + 10 then score -= 15 end -- longer than the song
                for _, line in lines do
                    if line.tr ~= nil then score += 3 break end
                end
                if lines[1].words ~= nil then score += 3 end
                if c.src == "program" then
                    score += c.assumed and 6 or 3 -- the program's own pick: kept unless something fits clearly better
                elseif ts < 0.45 or score < 55 then
                    return -- another song
                end
                if best == nil or score > best.score then
                    best = { src = c.src, score = score }
                    state.lyrics = lines
                    state.lyricsState = "ready"
                    state.lyricsSource = c.src
                    pcall(K.Log, "music", string.format("lyrics: %s (%.0f) \"%s\" - \"%s\"", c.src, score, tostring(c.title or ""), tostring(c.artist or "")))
                end
            end
            local function bestOf(list, take)
                for _, c in list do c.pre = baseScore(c, title, artist, duration) end
                table.sort(list, function(x, y) return x.pre > y.pre end)
                local out = {}
                for i = 1, math.min(take, #list) do
                    if list[i].pre >= 55 then out[#out + 1] = list[i] end
                end
                return out
            end
            local function start(fn)
                pending += 1
                task.spawn(function()
                    pcall(fn)
                    pending -= 1
                    if pending <= 0 and best == nil and wanted() then state.lyricsState = "missing" end
                end)
            end
            local q = HttpService:UrlEncode(title .. (artist ~= "" and (" " .. artist) or ""))

            --  the Now Playing program: it finds the lyrics a few seconds after the song starts, ask a few times
            start(function()
                for _ = 1, 6 do
                    if not wanted() then return end
                    local data = getJson(HOST .. "/api/lyric")
                    if data and data.hasLyric and type(data.lrc) == "string" and data.lrc ~= "" then
                        offer({
                            src = "program", title = data.title or title, artist = data.author or data.artist or artist,
                            dur = tonumber(data.duration), assumed = data.title == nil,
                            lrc = data.lrc, tr = data.hasTranslatedLyric and data.translatedLyric or "", wordLines = data.lines,
                        })
                        return
                    end
                    task.wait(2)
                end
            end)

            local s = settings()
            if not (s and s.Fallback ~= false and title ~= "") then return end

            --  LRCLIB: the exact lookup and the search
            start(function()
                local url = "https://lrclib.net/api/get?artist_name=" .. HttpService:UrlEncode(artist)
                    .. "&track_name=" .. HttpService:UrlEncode(title)
                    .. (duration > 0 and ("&duration=" .. math.floor(duration + 0.5)) or "")
                local d = getJson(url)
                if d and type(d.syncedLyrics) == "string" and d.syncedLyrics ~= "" then
                    offer({ src = "lrclib", title = d.trackName or d.name, artist = d.artistName, dur = tonumber(d.duration), lrc = d.syncedLyrics })
                end
            end)
            start(function()
                local list = getJson("https://lrclib.net/api/search?track_name=" .. HttpService:UrlEncode(title)
                    .. (artist ~= "" and ("&artist_name=" .. HttpService:UrlEncode(artist)) or ""))
                if type(list) ~= "table" then return end
                local cands = {}
                for _, d in list do
                    if type(d) == "table" and type(d.syncedLyrics) == "string" and d.syncedLyrics ~= "" then
                        cands[#cands + 1] = { src = "lrclib", title = d.trackName or d.name, artist = d.artistName, dur = tonumber(d.duration), lrc = d.syncedLyrics }
                    end
                end
                for _, c in bestOf(cands, 3) do offer(c) end
            end)

            --  NetEase: search, then the lyric (with its translation) of the two closest songs
            start(function()
                local data = getJson("https://music.163.com/api/search/get?s=" .. q .. "&type=1&limit=8&offset=0")
                local songs = data and data.result and data.result.songs
                if type(songs) ~= "table" then return end
                local cands = {}
                for _, song in songs do
                    local names = {}
                    for _, a in song.artists or {} do names[#names + 1] = tostring(a.name or "") end
                    cands[#cands + 1] = { src = "netease", id = song.id, title = song.name, artist = table.concat(names, " "), dur = (tonumber(song.duration) or 0) / 1000 }
                end
                for _, c in bestOf(cands, 2) do
                    if not wanted() then return end
                    local d = getJson("https://music.163.com/api/song/lyric?id=" .. tostring(c.id) .. "&lv=-1&tv=-1&kv=-1")
                    if d then
                        c.lrc = d.lrc and d.lrc.lyric
                        c.tr = d.tlyric and d.tlyric.lyric
                        if type(c.lrc) == "string" then offer(c) end
                    end
                end
            end)

            --  QQ Music: the suggestion list of the search box, then the lyric (with its translation)
            start(function()
                local data = getJson("https://c.y.qq.com/splcloud/fcgi-bin/smartbox_new.fcg?format=json&key=" .. q, { Referer = "https://y.qq.com/" })
                local items = data and data.data and data.data.song and data.data.song.itemlist
                if type(items) ~= "table" then return end
                local cands = {}
                for _, song in items do
                    cands[#cands + 1] = { src = "qq", mid = song.mid, title = song.name, artist = song.singer }
                end
                for _, c in bestOf(cands, 2) do
                    if not wanted() then return end
                    local d = getJson("https://c.y.qq.com/lyric/fcgi-bin/fcg_query_lyric_new.fcg?format=json&nobase64=1&g_tk=5381&songmid=" .. tostring(c.mid), { Referer = "https://y.qq.com/" })
                    if d and type(d.lyric) == "string" and d.lyric ~= "" then
                        c.lrc = unescapeHtml(d.lyric)
                        c.tr = type(d.trans) == "string" and unescapeHtml(d.trans) or nil
                        offer(c)
                    end
                end
            end)
        end

        --  cover: GET /api/cover (the picture itself), written to the workspace and shown with getcustomasset. The
        --  player updates the picture a moment after the title, so it is asked twice (1 s and 4 s after the change).
        local coverFiles, coverCounter = {}, 0
        local function applyCover(key, body)
            local ext
            if string.sub(body, 1, 4) == "\137PNG" then ext = ".png"
            elseif string.sub(body, 1, 2) == "\255\216" then ext = ".jpg"
            elseif string.sub(body, 1, 4) == "RIFF" then ext = ".webp"
            else return end
            local writefile_ = K.fn("writefile")
            local asset_ = K.fn("getcustomasset") or K.fn("getsynasset")
            if not (writefile_ and asset_) then return end
            local isfolder_, makefolder_ = K.fn("isfolder"), K.fn("makefolder")
            for _, dir in { "kiciarebuild", "kiciarebuild/music" } do
                if makefolder_ and isfolder_ and not isfolder_(dir) then pcall(makefolder_, dir) end
            end
            coverCounter += 1
            local path = "kiciarebuild/music/cover_" .. coverCounter .. ext
            if not pcall(writefile_, path, body) then return end
            table.insert(coverFiles, path)
            local ok, asset = pcall(asset_, path)
            if ok and type(asset) == "string" and asset ~= "" and state.key == key then
                state.cover = asset
                state.coverKey = key
            end
        end
        local function fetchCover(key)
            state.cover = nil
            state.coverColor = nil
            task.spawn(function()
                local lastSize
                for _, delay in { 1, 3 } do
                    task.wait(delay)
                    if not alive or state.key ~= key then return end
                    local s = settings()
                    if not (s and s.Cover ~= false) then return end
                    local body = httpGet(HOST .. "/api/cover", true)
                    if body and #body > 100 and #body ~= lastSize then
                        lastSize = #body
                        applyCover(key, body)
                        --  the colour of the cover (the program picks the most common colour of the picture)
                        local c = getJson(HOST .. "/api/cover/color")
                        if c and tonumber(c.r) and tonumber(c.g) and tonumber(c.b) and state.key == key then
                            state.coverColor = Color3.fromRGB(math.clamp(c.r, 0, 255), math.clamp(c.g, 0, 255), math.clamp(c.b, 0, 255))
                        end
                    end
                end
            end)
        end

        --  poll thread: /api/query once a second, /api/query/progress about 3 times a second ------------------------------
        task.spawn(function()
            local tick = 0
            while alive do
                local s = settings()
                if s and s.Enabled then
                    if tick % 3 == 0 then
                        local q, err = getJson(HOST .. "/api/query")
                        if q then
                            state.online = true
                            local player, track = q.player, q.track
                            state.hasSong = type(player) == "table" and player.hasSong == true and type(track) == "table"
                            if state.hasSong then
                                state.paused = player.isPaused == true
                                local title = tostring(track.title or "")
                                local artist = tostring(track.author or "")
                                local dur = tonumber(track.duration) or 0
                                if dur > 36000 then dur /= 1000 end
                                state.album = tostring(track.album or "")
                                state.duration = dur
                                local key = title .. "|" .. artist
                                if key ~= state.key then
                                    state.title, state.artist, state.key = title, artist, key
                                    state.posMs, state.posAt = 0, os.clock()
                                    fetchLyrics(key, title, artist, dur)
                                    fetchCover(key)
                                end
                                state.status = state.paused and "Paused" or "Playing"
                            else
                                state.status = "No song is playing"
                                state.key = ""
                                state.lyrics = nil
                                state.lyricsState = "none"
                            end
                        else
                            state.online = false
                            state.hasSong = false
                            state.status = "Now Playing service not found at " .. HOST .. (err and (" (" .. tostring(err) .. ")") or "")
                        end
                    end
                    if state.online and state.hasSong then
                        local p = getJson(HOST .. "/api/query/progress")
                        if p and tonumber(p.progress) then
                            state.posMs = tonumber(p.progress)
                            state.posAt = os.clock()
                        end
                    end
                    tick += 1
                    task.wait(state.online and 0.33 or 2)
                else
                    task.wait(1)
                end
            end
        end)

        --  current position in ms, run forward between polls ----------------------------------------------------------------
        local function positionMs(offset)
            local pos = state.posMs
            if not state.paused then pos += (os.clock() - state.posAt) * 1000 end
            if state.duration > 0 then pos = math.min(pos, state.duration * 1000) end
            return pos + (offset or 0)
        end
        local function currentLine(pos)
            local lines = state.lyrics
            if not lines then return nil, nil end
            local lo, hi, found = 1, #lines, nil
            while lo <= hi do
                local mid = (lo + hi) // 2
                if lines[mid].t <= pos then found = mid; lo = mid + 1 else hi = mid - 1 end
            end
            return found, found and lines[found] or nil
        end
        local function clockText(seconds)
            seconds = math.max(0, math.floor(seconds))
            return string.format("%d:%02d", seconds // 60, seconds % 60)
        end

        --  helpers ---------------------------------------------------------------------------------------------------
        local function create(className, props)
            local instance = Instance.new(className)
            --  Roblox translates a label whose text is a whole entry of the game's localization table ("R" became
            --  "右" in a Chinese client): the lyrics and the player texts must stay as they are
            if className == "TextLabel" or className == "TextButton" then
                pcall(function() instance.AutoLocalize = false end)
            end
            for k, v in props do
                if k ~= "Parent" then instance[k] = v end
            end
            instance.Parent = props.Parent
            return instance
        end
        local written = setmetatable({}, { __mode = "k" })
        local function put(instance, property, value)
            local row = written[instance]
            if row == nil then row = {}; written[instance] = row end
            if row[property] ~= value then
                row[property] = value
                instance[property] = value
            end
        end

        --  HUD (2D): cover, title, artist, progress, current line -------------------------------------------------------
        local W, H = 340, 104
        local TX = 92 -- the text starts right of the cover picture
        local gui = create("ScreenGui", {
            Name = HttpService:GenerateGUID(false),
            ResetOnSpawn = false,
            IgnoreGuiInset = true,
            DisplayOrder = 84,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
            Parent = K.hudParent(),
        })
        local root = create("Frame", {
            Name = "MusicHud",
            BackgroundColor3 = BG,
            BackgroundTransparency = 0.12,
            BorderSizePixel = 0,
            Active = true,
            Position = UDim2.fromScale(0.02, 0.4),
            Size = UDim2.fromOffset(W, H),
            Visible = false,
            ClipsDescendants = true,
            Parent = gui,
        })
        create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = root })
        create("UIStroke", { Color = LINE, Thickness = 1, Parent = root })
        local hudScale = create("UIScale", { Parent = root })
        local function label(x, y, w, h, size, font, color, align)
            return create("TextLabel", {
                BackgroundTransparency = 1, BorderSizePixel = 0,
                Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
                Font = font, Text = "", TextSize = size, TextColor3 = color,
                TextStrokeTransparency = 0.7, TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = align or Enum.TextXAlignment.Left, ZIndex = 3, Parent = root,
            })
        end
        local coverFrame = create("Frame", { BackgroundColor3 = LINE, BorderSizePixel = 0, Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(72, 72), ZIndex = 3, Parent = root })
        create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = coverFrame })
        local coverImage = create("ImageLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Image = "", ZIndex = 4, Parent = coverFrame })
        create("UICorner", { CornerRadius = UDim.new(0, 4), Parent = coverImage })
        local hudTitle = label(TX, 8, W - TX - 10, 20, 15, FONT_BOLD, WHITE)
        local hudArtist = label(TX, 28, W - TX - 10, 16, 12, FONT, GREY)
        local barBack = create("Frame", { BackgroundColor3 = LINE, BorderSizePixel = 0, Position = UDim2.fromOffset(TX, 52), Size = UDim2.fromOffset(W - TX - 10, 3), ZIndex = 3, Parent = root })
        local barFill = create("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 4, Parent = barBack })
        local hudTime = label(TX, 60, W - TX - 10, 14, 11, FONT, GREY)
        local hudLine = label(10, 84, W - 20, 18, 13, FONT_BOLD, WHITE, Enum.TextXAlignment.Center)
        local drag = K.MakeHudDraggable(root, function(px, py)
            config:Set({ "MusicLyrics", "PosX" }, px)
            config:Set({ "MusicLyrics", "PosY" }, py)
        end)

        --  3D lyrics -----------------------------------------------------------------------------------------------------
        --  Each line is a part that always faces the camera (transparent, with a SurfaceGui on it) holding one TextLabel
        --  per glyph. There are two of them: the new line and the one that is fading out, each at its own place.
        local CANVAS_W, CANVAS_H = 1000, 230
        local PART_W, PART_H = 20, 4.6
        local MAIN_SIZE, TR_SIZE = 64, 40
        local MAX_ROW_W = CANVAS_W - 60
        local MAIN_Y = CANVAS_H * 0.40 -- vertical centre of the sung line
        local TR_Y = CANVAS_H * 0.84   -- the translation

        local widthCache = {}
        local function charWidth(ch, size)
            local key = ch .. size
            local w = widthCache[key]
            if w == nil then
                w = TextService:GetTextSize(ch, size, FONT_BOLD, Vector2.new(100000, 1000)).X
                if ch == " " then w = math.max(w, size * 0.3) end
                widthCache[key] = w
            end
            return w
        end
        --  wraps at MAX_ROW_W: Latin breaks on the last space, CJK anywhere; returns rows of { ch, w } and the row widths
        local function layoutRows(chars, size)
            local rows, row, rowW, lastSpace = {}, {}, 0, nil
            local function flush()
                table.insert(rows, row)
                row, rowW, lastSpace = {}, 0, nil
            end
            for _, ch in chars do
                local w = charWidth(ch, size)
                if rowW + w > MAX_ROW_W and #row > 0 then
                    if lastSpace and ch ~= " " then
                        local tail = {}
                        for i = #row, lastSpace + 1, -1 do table.insert(tail, 1, table.remove(row, i)) end
                        table.remove(row, lastSpace)
                        flush()
                        for _, item in tail do
                            table.insert(row, item)
                            rowW += item.w
                            if item.ch == " " then lastSpace = #row end
                        end
                    else
                        flush()
                    end
                end
                if not (ch == " " and #row == 0) then
                    table.insert(row, { ch = ch, w = w })
                    rowW += w
                    if ch == " " then lastSpace = #row end
                end
            end
            if #row > 0 then flush() end
            return rows
        end

        local function newSlot()
            local part = create("Part", {
                Name = HttpService:GenerateGUID(false),
                Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
                Transparency = 1, Size = Vector3.new(PART_W, PART_H, 0.05),
            })
            local sgui = create("SurfaceGui", {
                Name = HttpService:GenerateGUID(false),
                Face = Enum.NormalId.Front,
                SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
                CanvasSize = Vector2.new(CANVAS_W, CANVAS_H),
                AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false, Enabled = false,
                Adornee = part, Parent = K.hudParent(),
            })
            local tr = create("TextLabel", {
                BackgroundTransparency = 1, BorderSizePixel = 0,
                AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CANVAS_W / 2, TR_Y),
                Size = UDim2.fromOffset(10, TR_SIZE + 8), Font = FONT, Text = "", TextSize = TR_SIZE,
                TextColor3 = WHITE, TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 1,
                TextTransparency = 1, Parent = sgui,
            })
            return {
                part = part, sgui = sgui, tr = tr, glyphs = {},
                alpha = 0, target = 0, line = nil, lineStart = 0, span = 4000, total = 0,
                pos = nil, yaw = 0, pitch = 0,
            }
        end
        local slots = { newSlot(), newSlot() }
        local wallParams = RaycastParams.new() -- Stick To Walls: what the line is pasted on
        wallParams.RespectCanCollide = true
        local NEAR_DIST = 0.6 -- Neon Glow: how far in front of the camera a floating line is drawn (see the placement)
        local occParams = RaycastParams.new() -- Neon Glow: is something (the held weapon, a wall) between the camera and the line?
        local localPlayer = game:GetService("Players").LocalPlayer
        local bloom = nil -- Neon Glow: a bloom of its own while the lyrics are on screen, the game may have none
        --  ONE bloom for both the 3D lyrics and the Lyrics Over Enemies (same Neon Glow / Lyrics Bloom settings)
        local function syncBloom(s, want)
            if want then
                if bloom == nil then
                    pcall(function()
                        bloom = Instance.new("BloomEffect")
                        bloom.Name = HttpService:GenerateGUID(false)
                        bloom.Size = 24
                        bloom.Parent = game:GetService("Lighting")
                    end)
                end
                -- the bloom only lifts what is brighter than the threshold: raise it and just the lyrics glow
                if bloom ~= nil then
                    put(bloom, "Intensity", math.clamp(s.BloomLevel or 0.7, 0.1, 3))
                    put(bloom, "Threshold", math.clamp(s.BloomThreshold or 0.95, 0.5, 3))
                end
            elseif bloom ~= nil then
                pcall(function() bloom:Destroy() end)
                bloom = nil
            end
        end
        local active = 1
        local shownIndex, shownLyrics = nil, nil

        local function clearGlyphs(slot)
            for _, g in slot.glyphs do
                g.label:Destroy()
                if g.mlabel ~= nil then g.mlabel:Destroy() end
            end
            slot.glyphs = {}
        end
        --  builds the glyph labels of one line (positions in canvas pixels) and the timing of every glyph
        local function setSlotLine(slot, line, nextLine, spread)
            clearGlyphs(slot)
            slot.line = line
            slot.yaw = (math.random() * 2 - 1) * spread
            slot.pitch = (math.random() * 2 - 1) * spread * 0.35
            slot.pos = nil
            slot.locked = nil
            slot.total = 0
            slot.tr.Text = ""
            if not line or line.text == "" then return end

            local chars = {}
            for _, cp in utf8.codes(line.text) do table.insert(chars, utf8.char(cp)) end
            local size = MAIN_SIZE
            local rows = layoutRows(chars, size)
            local guard = 0
            while #rows > 2 and size > 22 and guard < 6 do
                size = math.floor(size * 0.85)
                rows = layoutRows(chars, size)
                guard += 1
            end
            local count = 0
            for _, row in rows do
                for _, item in row do if item.ch ~= " " then count += 1 end end
            end
            slot.total = count

            --  word timing: glyph k (counting the glyphs, not the spaces) belongs to the word whose glyphs cover k.
            --  The words have to spell the same text as the line; if they do not, the line is timed as a whole.
            local wordOf
            if line.words then
                local map, k = {}, 0
                for wi, w in line.words do
                    local n = 0
                    for _, cp in utf8.codes(w.text) do
                        if not string.find(utf8.char(cp), "^%s$") then
                            n += 1
                            map[k] = { word = wi, within = n - 1 }
                            k += 1
                        end
                    end
                    w.n = math.max(n, 1)
                end
                if k == count then wordOf = map end
            end
            local duration = math.max(400, (nextLine and (nextLine.t - line.t) or 5000))
            slot.span = math.clamp(duration, 600, 9000) * 0.88
            local reveal = math.min(math.max(250, count * 55), duration * 0.6)
            local rowH = size * 1.2
            local top = MAIN_Y - (#rows * rowH) / 2 + rowH / 2
            local index = 0
            local wordStart, newWord = 0, true -- first glyph of the word a glyph belongs to
            for r, row in rows do
                newWord = true
                local rowW = 0
                for _, item in row do rowW += item.w end
                local x = (CANVAS_W - rowW) / 2
                local y = top + (r - 1) * rowH
                for _, item in row do
                    if item.ch == " " then newWord = true end
                    if item.ch ~= " " then
                        if newWord then wordStart = index; newWord = false end
                        local label = create("TextLabel", {
                            BackgroundTransparency = 1, BorderSizePixel = 0,
                            AnchorPoint = Vector2.new(0.5, 0.5),
                            Position = UDim2.fromOffset(x + item.w / 2, y),
                            Size = UDim2.fromOffset(item.w + 4, size + 8),
                            Font = FONT_BOLD, Text = item.ch, TextSize = size, TextColor3 = WHITE,
                            TextStrokeColor3 = Color3.new(0, 0, 0), TextStrokeTransparency = 1,
                            TextTransparency = 1, Parent = slot.sgui,
                        })
                        local scale = create("UIScale", { Parent = label })
                        local stroke = create("UIStroke", {
                            ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual,
                            Color = WHITE, Thickness = 0, Transparency = 1, Parent = label,
                        })
                        local info = wordOf and wordOf[index]
                        table.insert(slot.glyphs, {
                            label = label, scale = scale, stroke = stroke,
                            cx = x + item.w / 2, cy = y, index = index,
                            --  glow width: thin enough that the small holes of a letter (R, e, a) stay open
                            glow = math.clamp(size * 0.035, 1.5, 3),
                            --  a glyph with a word appears when the word starts; the others one after the other
                            word = info and info.word or nil,
                            within = info and info.within or 0,
                            appear = info and math.max(0, line.words[info.word].t - line.t)
                                or (count <= 1 and 0 or (wordStart / (count - 1)) * reveal),
                            --  a line without word times: with Word Pop on, the words appear as the line is sung (a whole word at
                            --  once, never letter by letter)
                            sungAppear = (wordStart / count) * slot.span,
                        })
                        index += 1
                    end
                    x += item.w
                end
            end
            if line.tr and line.tr ~= "" then
                local trSize = TR_SIZE
                local w = TextService:GetTextSize(line.tr, trSize, FONT, Vector2.new(100000, 1000)).X
                if w > MAX_ROW_W then
                    trSize = math.max(14, math.floor(trSize * MAX_ROW_W / w))
                    w = TextService:GetTextSize(line.tr, trSize, FONT, Vector2.new(100000, 1000)).X
                end
                slot.tr.Text = line.tr
                slot.tr.TextSize = trSize
                slot.tr.Size = UDim2.fromOffset(w + 6, trSize + 8)
            end
        end

        --  deterministic wiggle in [-1, 1] for one glyph on one wiggle frame
        local function hash(i, frame, salt)
            local h = (i * 73856093 + frame * 19349663 + salt * 83492791) % 2147483647
            h = (h * 1103515245 + 12345) % 2147483648
            return (h % 65536) / 32768 - 1
        end

        --  Island (NeoRaven's MusicIsland): a pill at the top centre that opens into a card with the cover, title, artist,
        --  the current line, the progress and the transport buttons. It opens while the mouse is over it, while the menu is
        --  open, and for a few seconds after the song or the play state changes. The buttons send the commands to the
        --  program (they need the mouse, so they work while the menu is open or the mouse is free).
        local UserInputService = game:GetService("UserInputService")
        local ISL_W, ISL_H = 300, 150
        local PILL_W, PILL_H = 210, 38
        local function control(cmd)
            if type(httpRequest) ~= "function" then return end
            if cmd == "toggle" then
                state.posMs, state.posAt = positionMs(0), os.clock()
                state.paused = not state.paused
            end
            task.spawn(function()
                pcall(httpRequest, { Url = HOST .. "/api/control?cmd=" .. cmd, Method = "GET", Headers = { ["X-NowPlaying"] = "1" } })
            end)
        end
        local islandFrame = create("Frame", {
            Name = "MusicIsland", BackgroundColor3 = Color3.fromRGB(10, 10, 14), BackgroundTransparency = 0.04,
            BorderSizePixel = 0, Active = true, AnchorPoint = Vector2.new(0.5, 0),
            Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(PILL_W, PILL_H),
            Visible = false, ClipsDescendants = true, Parent = gui,
        })
        local islandCorner = create("UICorner", { CornerRadius = UDim.new(0, 19), Parent = islandFrame })
        local islandScale = create("UIScale", { Parent = islandFrame })
        create("UIStroke", { Color = LINE, Thickness = 1, Transparency = 0.3, Parent = islandFrame })
        local function islandText(size, font, color, align)
            return create("TextLabel", {
                BackgroundTransparency = 1, BorderSizePixel = 0, Font = font, Text = "", TextSize = size,
                TextColor3 = color, TextTruncate = Enum.TextTruncate.AtEnd, TextXAlignment = align or Enum.TextXAlignment.Left,
                ZIndex = 3, Parent = islandFrame,
            })
        end
        local iCover = create("Frame", { BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3, Parent = islandFrame })
        create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = iCover })
        local iCoverImage = create("ImageLabel", { BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), ScaleType = Enum.ScaleType.Crop, Image = "", ZIndex = 4, Parent = iCover })
        create("UICorner", { CornerRadius = UDim.new(0, 6), Parent = iCoverImage })
        local iTitle = islandText(13, FONT_BOLD, WHITE)
        local iArtist = islandText(12, FONT, GREY)
        local iLine = islandText(13, FONT_BOLD, WHITE, Enum.TextXAlignment.Center)
        local iTimeL = islandText(10, FONT, GREY)
        local iTimeR = islandText(10, FONT, GREY, Enum.TextXAlignment.Right)
        local iBarBack = create("Frame", { BackgroundColor3 = LINE, BorderSizePixel = 0, ZIndex = 3, Parent = islandFrame })
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = iBarBack })
        local iBarFill = create("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), ZIndex = 4, Parent = iBarBack })
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = iBarFill })
        local iBars = {}
        for i = 1, 3 do
            iBars[i] = create("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 1), Size = UDim2.fromOffset(3, 4), ZIndex = 3, Parent = islandFrame })
        end
        local function islandButton(text, cmd, dx)
            local b = create("TextButton", {
                BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false,
                AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(ISL_W / 2 + dx, 114),
                Size = UDim2.fromOffset(46, 28), Font = FONT_BOLD, Text = text, TextSize = 15, TextColor3 = WHITE,
                TextTransparency = 1, ZIndex = 5, Parent = islandFrame,
            })
            create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = b })
            b.MouseEnter:Connect(function() if b.TextTransparency < 0.3 then b.BackgroundTransparency = 0.88 end end)
            b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
            b.MouseButton1Click:Connect(function() control(cmd) end)
            return b
        end
        local iPrev = islandButton("\226\151\128\226\151\128", "prev", -58)   -- ◀◀
        local iPlay = islandButton("\226\150\182", "toggle", 0)               -- ▶ / ▌▌
        local iNext = islandButton("\226\150\182\226\150\182", "next", 58)    -- ▶▶
        local iButtons = { iPrev, iPlay, iNext }
        -- the pause sign is drawn (two bars) so it is as big as the play triangle; the font draws ▌▌ much larger than ▶
        local iPauseBars = {}
        for i = 1, 2 do
            iPauseBars[i] = create("Frame", {
                BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, (i == 1 and -3.5 or 3.5), 0.5, 0), Size = UDim2.fromOffset(4, 14),
                Visible = false, ZIndex = 6, Parent = iPlay,
            })
            create("UICorner", { CornerRadius = UDim.new(0, 1.5), Parent = iPauseBars[i] })
        end

        --  the same three controls on the Card (previous / play-pause / next), right of the time. Like the island's they need
        --  the mouse: they work while the menu is open or the mouse is free.
        local function cardButton(text, cmd, x)
            local b = create("TextButton", {
                BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false,
                Position = UDim2.fromOffset(x, 60), Size = UDim2.fromOffset(34, 22), Font = FONT_BOLD, Text = text,
                TextSize = 14, TextColor3 = WHITE, ZIndex = 5, Parent = root,
            })
            create("UICorner", { CornerRadius = UDim.new(0, 8), Parent = b })
            b.MouseEnter:Connect(function() b.BackgroundTransparency = 0.88 end)
            b.MouseLeave:Connect(function() b.BackgroundTransparency = 1 end)
            b.MouseButton1Click:Connect(function() control(cmd) end)
            return b
        end
        local cardPrev = cardButton("\226\151\128\226\151\128", "prev", W - 10 - 34 - 36 * 2)   -- ◀◀
        local cardPlay = cardButton("\226\150\182", "toggle", W - 10 - 34 - 36)                   -- ▶ / drawn bars
        local cardNext = cardButton("\226\150\182\226\150\182", "next", W - 10 - 34)            -- ▶▶
        cardPlay.TextSize = 20
        local cardPauseBars = {} -- the pause sign is drawn (the font draws ▌▌ much larger than ▶), as on the island
        for i = 1, 2 do
            cardPauseBars[i] = create("Frame", {
                BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.new(0.5, (i == 1 and -3 or 3), 0.5, 0), Size = UDim2.fromOffset(3, 11),
                Visible = false, ZIndex = 6, Parent = cardPlay,
            })
            create("UICorner", { CornerRadius = UDim.new(0, 1.5), Parent = cardPauseBars[i] })
        end

        --  Material 3 wavy progress indicator (https://m3.material.io/components/progress-indicators): the played part is a wave
        --  that runs forward while the song plays and flattens when it is paused, then a gap, the straight remaining track and
        --  the stop dot at its end. Made of short rounded segments laid along a sine curve.
        local function makeWaveLocal(parent, width)
            local THICK, AMP, LENGTH, STEP, MID = 4, 2.6, 30, 3, 8
            local holder = create("Frame", {
                Name = "Wave", BackgroundTransparency = 1, BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromOffset(width, MID * 2), ZIndex = 6, Visible = false, Parent = parent,
            })
            local segs = {}
            for i = 1, math.ceil(width / STEP) do
                local f = create("Frame", {
                    BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(STEP + 1.5, THICK),
                    ZIndex = 6, Visible = false, Parent = holder,
                })
                create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = f })
                segs[i] = f
            end
            local track = create("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(0, THICK), ZIndex = 6, Parent = holder })
            create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = track })
            local dot = create("Frame", { BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(THICK, THICK), ZIndex = 6, Parent = holder })
            create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = dot })
            local wave = { amp = 0, phase = 0, painted = -1, lastFrac = -1, lastColor = nil, lastTransparency = nil }
            local K2 = 2 * math.pi / LENGTH
            function wave.hide()
                if holder.Visible then holder.Visible = false end
            end
            function wave.update(frac, color, trackColor, transparency, playing, dt)
                if not holder.Visible then holder.Visible = true wave.painted = -1 end
                wave.amp += ((playing and AMP or 0) - wave.amp) * (1 - math.exp(-dt / 0.18))
                if playing then wave.phase = (wave.phase + dt * 4) % (2 * math.pi) end
                local now = os.clock()
                local moving = wave.amp > 0.05
                local changed = frac ~= wave.lastFrac or color ~= wave.lastColor or transparency ~= wave.lastTransparency
                if not changed and not (moving and now - wave.painted > 1 / 30) and wave.painted >= 0 then return end
                wave.painted = now
                wave.lastFrac, wave.lastColor, wave.lastTransparency = frac, color, transparency
                local fillX = frac * width
                for i, seg in segs do
                    local x = (i - 0.5) * STEP
                    if x <= fillX then
                        local arg = K2 * x - wave.phase
                        local slope = wave.amp * K2 * math.cos(arg)
                        seg.Position = UDim2.fromOffset(x, MID + wave.amp * math.sin(arg))
                        seg.Size = UDim2.fromOffset(STEP * math.sqrt(1 + slope * slope) + 1.5, THICK)
                        seg.Rotation = math.deg(math.atan(slope))
                        seg.BackgroundColor3 = color
                        seg.BackgroundTransparency = transparency
                        if not seg.Visible then seg.Visible = true end
                    elseif seg.Visible then
                        seg.Visible = false
                    end
                end
                local from, to = fillX + 6, width - THICK - 3
                if to - from > 2 then
                    track.Position = UDim2.fromOffset(from, MID)
                    track.Size = UDim2.fromOffset(to - from, THICK)
                    track.BackgroundColor3 = trackColor
                    track.BackgroundTransparency = transparency
                    track.Visible = true
                else
                    track.Visible = false
                end
                dot.Position = UDim2.fromOffset(width - THICK / 2, MID)
                dot.BackgroundColor3 = color
                dot.BackgroundTransparency = transparency
                dot.Visible = frac < 0.985
            end
            return wave
        end
        --  The wavy progress bar now comes from the Material 3 library (MD3.ProgressIndicator.Linear with Wavy = true: custom
        --  colours, fading, and a flat state while paused). Same interface as the bar above, which stays as the fallback for
        --  a library without it (or one that is not loaded yet: the library is only looked up, never downloaded, from here).
        local function makeWave(parent, width)
            local fallback, indicator = nil, nil
            local lastColor, lastTrack, lastTransparency, lastPlaying
            local function tryLibrary()
                local lib = K.MD3 ~= nil and K.MD3._lib or nil
                local PI = type(lib) == "table" and lib.ProgressIndicator or nil
                if type(PI) ~= "table" or type(PI.Linear) ~= "function" then return nil end
                local ok, obj = pcall(PI.Linear, {
                    Wavy = true, Value = 0, Size = UDim2.fromOffset(width, 16), ZIndex = 6,
                    Thickness = 4, Amplitude = 2.6, Wavelength = 30,
                    Name = "Wave", Parent = parent,
                })
                if not ok or type(obj) ~= "table" or obj.Instance == nil or obj.SetValue == nil then return nil end
                obj.Instance.AnchorPoint = Vector2.new(0, 0.5)
                obj.Instance.Position = UDim2.fromScale(0, 0.5)
                obj.Instance.Visible = false
                K.onUnload(function() pcall(function() obj:Destroy() end) end)
                return obj
            end
            local wave = {}
            function wave.hide()
                if indicator ~= nil then
                    if indicator.Instance.Visible then indicator.Instance.Visible = false end
                elseif fallback ~= nil then
                    fallback.hide()
                end
            end
            function wave.update(frac, color, trackColor, transparency, playing, dt)
                if indicator == nil and fallback == nil then
                    indicator = tryLibrary()
                    if indicator == nil then fallback = makeWaveLocal(parent, width) end
                end
                if indicator == nil then
                    fallback.update(frac, color, trackColor, transparency, playing, dt)
                    return
                end
                local inst = indicator.Instance
                if not inst.Visible then inst.Visible = true end
                indicator:SetValue(frac)
                if color ~= lastColor or trackColor ~= lastTrack then
                    lastColor, lastTrack = color, trackColor
                    indicator:SetColors(color, trackColor)
                end
                if transparency ~= lastTransparency then
                    lastTransparency = transparency
                    indicator:SetTransparency(transparency)
                end
                if playing ~= lastPlaying then
                    lastPlaying = playing
                    indicator:SetWaving(playing)
                end
            end
            return wave
        end
        local m3Wave = false
        local cardWave = makeWave(barBack, W - TX - 10)
        local islandWave = makeWave(iBarBack, ISL_W - 28)

        --  Material 3: with the Material 3 style the card and the island wear the menu's theme (colours, rounded shapes, font)
        local m3Corner = 0
        local rootCorner = root:FindFirstChildOfClass("UICorner")
        local ISLAND_BG = Color3.fromRGB(10, 10, 14)
        local current = { WHITE, GREY, BG, LINE, ISLAND_BG }
        local DEFAULTS = { WHITE, GREY, BG, LINE, ISLAND_BG }
        local function skin()
            local p = K.M3HudSkin ~= nil and K.M3HudSkin.palette() or nil
            local new = DEFAULTS
            if p ~= nil then new = { p.Text, p.Muted, p.Bg, p.Line, p.Bg } end
            local function map(c)
                for i = 1, 5 do
                    if current[i] == c then return new[i] end
                end
                return c
            end
            WHITE, GREY, BG, LINE = new[1], new[2], new[3], new[4]
            root.BackgroundColor3 = BG
            root.BackgroundTransparency = p ~= nil and 0.04 or 0.12
            islandFrame.BackgroundColor3 = new[5]
            m3Corner = p ~= nil and 6 or 0
            m3Wave = p ~= nil
            barBack.BackgroundTransparency = m3Wave and 1 or 0
            barFill.BackgroundTransparency = m3Wave and 1 or 0
            if not m3Wave then
                cardWave.hide()
                islandWave.hide()
            end
            if rootCorner ~= nil then rootCorner.CornerRadius = UDim.new(0, p ~= nil and p.Radius or 4) end
            for _, container in { root, islandFrame } do
                for _, d in container:GetDescendants() do
                    if d:IsA("TextLabel") or d:IsA("TextButton") then
                        if d:GetAttribute("m3b") == nil then d:SetAttribute("m3b", d.Font == Enum.Font.GothamBold) end
                        d.TextColor3 = map(d.TextColor3)
                        if d:IsA("TextLabel") then d.TextStrokeTransparency = p ~= nil and 1 or 0.7 end
                        if p ~= nil and p.Face ~= nil then
                            d.FontFace = d:GetAttribute("m3b") and p.Bold or p.Face
                        else
                            d.Font = d:GetAttribute("m3b") and FONT_BOLD or FONT
                        end
                        if d:IsA("TextButton") then d.BackgroundColor3 = map(d.BackgroundColor3) end
                    elseif d:IsA("UICorner") then
                        if d:GetAttribute("m3r") == nil then d:SetAttribute("m3r", d.CornerRadius.Offset) end
                        local r = d:GetAttribute("m3r")
                        if p == nil then
                            d.CornerRadius = UDim.new(0, r)
                        elseif d.CornerRadius.Scale == 0 and r > 3 and r < 15 then
                            d.CornerRadius = UDim.new(0, p.Radius)
                        end
                    elseif d:IsA("UIStroke") then
                        d.Color = map(d.Color)
                    elseif d:IsA("Frame") or d:IsA("ImageLabel") then
                        if d.BackgroundTransparency < 1 then d.BackgroundColor3 = map(d.BackgroundColor3) end
                    end
                end
            end
            for _, container in { root, islandFrame } do
                for _, d in container:GetChildren() do
                    if d:IsA("UIStroke") then d.Color = LINE end
                end
            end
            current = new
        end
        if K.M3HudSkin ~= nil then K.M3HudSkin.register(skin) end

        local islandOpen, expandUntil, lastKey, lastPaused = 0, 0, "", true
        local function lerp(a, b, t) return a + (b - a) * t end
        local function updateIsland(s, show, accent, dt)
            put(islandFrame, "Visible", show)
            if not show then return end
            local now = os.clock()
            if state.key ~= lastKey or state.paused ~= lastPaused then
                lastKey, lastPaused = state.key, state.paused
                expandUntil = now + 4
            end
            --  mouse over the island (the pill or the card)
            local m = UserInputService:GetMouseLocation()
            local p, z = islandFrame.AbsolutePosition, islandFrame.AbsoluteSize
            local hover = m.X >= p.X and m.X <= p.X + z.X and m.Y >= p.Y and m.Y <= p.Y + z.Y
            local want = (hover or K.MenuOpen == true or now < expandUntil) and state.hasSong and 1 or 0
            islandOpen += (want - islandOpen) * (1 - math.exp(-dt / 0.07))
            local e = islandOpen
            local open = math.clamp((e - 0.45) / 0.55, 0, 1) -- the open-only parts fade in late
            local closed = 1 - math.clamp(e / 0.5, 0, 1)

            put(islandScale, "Scale", (s.Scale or 100) / 100)   -- the "HUD Scale" slider sizes the island too
            put(islandFrame, "Position", UDim2.new(0.5, 0, 0, s.IslandY or 10))
            islandFrame.Size = UDim2.fromOffset(lerp(PILL_W, ISL_W, e), lerp(PILL_H, ISL_H, e))
            islandCorner.CornerRadius = UDim.new(0, lerp(19, 24, e) + m3Corner)
            local coverSize = lerp(28, 56, e)
            iCover.Position = UDim2.fromOffset(lerp(5, 14, e), lerp(5, 14, e))
            iCover.Size = UDim2.fromOffset(coverSize, coverSize)
            local showCover = s.Cover ~= false and state.hasSong and state.cover ~= nil and state.coverKey == state.key
            put(iCoverImage, "Image", showCover and state.cover or "")

            local textX = lerp(40, 80, e)
            iTitle.Position = UDim2.fromOffset(textX, lerp(0, 16, e))
            iTitle.Size = UDim2.fromOffset(lerp(PILL_W - 40 - 34, ISL_W - 80 - 14, e), lerp(PILL_H, 20, e))
            iTitle.TextSize = lerp(13, 15, e)
            if state.hasSong then
                put(iTitle, "Text", state.title)
                put(iArtist, "Text", state.artist .. (state.album ~= "" and (" - " .. state.album) or ""))
            else
                put(iTitle, "Text", "Music Lyrics")
                put(iArtist, "Text", state.status)
            end
            iArtist.Position = UDim2.fromOffset(80, 36)
            iArtist.Size = UDim2.fromOffset(ISL_W - 94, 16)
            iArtist.TextTransparency = 1 - open
            iLine.Position = UDim2.fromOffset(14, 76)
            iLine.Size = UDim2.fromOffset(ISL_W - 28, 20)
            iLine.TextColor3 = accent
            iLine.TextTransparency = 1 - open
            local _, line = currentLine(positionMs(s.Offset or 0))
            local lyricText = line and line.text or ""
            if lyricText == "" then
                lyricText = state.lyricsState == "loading" and "..." or (state.lyricsState == "missing" and "no lyrics found" or "")
            end
            put(iLine, "Text", lyricText)

            local pos = positionMs(0)
            local fraction = state.duration > 0 and math.clamp(pos / (state.duration * 1000), 0, 1) or 0
            iBarBack.Position = UDim2.fromOffset(14, 106)
            iBarBack.Size = UDim2.fromOffset(ISL_W - 28, 3)
            iBarBack.BackgroundTransparency = m3Wave and 1 or 1 - open
            iBarFill.Size = UDim2.fromScale(fraction, 1)
            iBarFill.BackgroundColor3 = accent
            iBarFill.BackgroundTransparency = m3Wave and 1 or 1 - open
            if m3Wave and open > 0.02 then
                islandWave.update(fraction, accent, LINE, 1 - open, state.hasSong and not state.paused, dt)
            else
                islandWave.hide()
            end
            local timeY = m3Wave and 112 or 108
            iTimeL.Position = UDim2.fromOffset(14, timeY)
            iTimeL.Size = UDim2.fromOffset(60, 12)
            iTimeR.Position = UDim2.fromOffset(ISL_W - 14 - 60, timeY)
            iTimeR.Size = UDim2.fromOffset(60, 12)
            put(iTimeL, "Text", clockText(pos / 1000))
            put(iTimeR, "Text", clockText(state.duration))
            iTimeL.TextTransparency = 1 - open
            iTimeR.TextTransparency = 1 - open

            iPlay.Text = state.paused and "\226\150\182" or "" -- ▶ (paused) or the drawn bars (playing)
            iPlay.TextSize = 24
            for _, b in iButtons do
                b.TextTransparency = 1 - open
                b.Active = open > 0.8
                b.TextColor3 = b == iPlay and accent or WHITE
            end
            for _, bar in iPauseBars do
                bar.Visible = not state.paused and open > 0.02
                bar.BackgroundColor3 = accent
                bar.BackgroundTransparency = 1 - open
            end

            --  the little equaliser on the closed pill
            for i, bar in iBars do
                local h = state.paused and 4 or (6 + (math.sin(now * (5 + i * 1.9) + i * 2) * 0.5 + 0.5) * 14)
                bar.Position = UDim2.fromOffset(PILL_W - 26 + (i - 1) * 6, PILL_H / 2 + 8)
                bar.Size = UDim2.fromOffset(3, h)
                bar.BackgroundColor3 = accent
                bar.BackgroundTransparency = 1 - closed
            end
        end

        --  The look of one line (shared by the 3D lyrics and the Lyrics Over Enemies): the same settings, the same animation
        local WIGGLE_FPS = 8
        local function lyricStyle(s, accent)
            local ink = Color3.new(1, 1, 1)
            return {
                ink = ink, sungInk = accent:Lerp(ink, 0.25),
                lyricOp = math.clamp((s.Opacity or 100) / 100, 0.1, 1),
                rainbowPhase = (os.clock() * 0.15) % 1,
                wiggle = s.Wiggle ~= false,
                glow = s.Glow ~= false,
                --  Neon: a text cannot have a material, but a SurfaceGui can be emissive: Brightness above 1 makes the glyphs
                --  shine like a Neon part (Roblox adds the bloom around them when Bloom / Future lighting is on)
                neon = s.NeonGlow == true, -- off unless switched on; does not need the plain Glow
                wordPop = s.WordPop ~= false,
                showTr = s.Translation ~= false,
                rainbow = s.Rainbow == true,
                frame = math.floor(os.clock() * WIGGLE_FPS),
            }
        end
        --  the glyphs (and the translation) of one slot: appear, fill while sung, wiggle, neon / glow
        local function animateGlyphs(sl, pos, st)
            local wordPop, lyricOp, rainbow, rainbowPhase = st.wordPop, st.lyricOp, st.rainbow, st.rainbowPhase
            local ink, sungInk, wiggle, frame, glow, neon, showTr = st.ink, st.sungInk, st.wiggle, st.frame, st.glow, st.neon, st.showTr
            --  glyphs
            local line = sl.line
            local elapsed = pos - line.t
            local progress = math.clamp(elapsed / sl.span, 0, 1)
            local total = math.max(sl.total, 1)
            for _, g in sl.glyphs do
                --  word-timed glyphs appear when their word starts; the others when the singing reaches them
                --  (Word Pop on) or one after the other in about half a second (off)
                local t = elapsed - ((g.word or not wordPop) and g.appear or g.sungAppear)
                local label = g.label
                if t < 0 then
                    label.TextTransparency = 1
                    label.TextStrokeTransparency = 1
                    g.stroke.Transparency = 1
                else
                    local k = math.clamp(t / 160, 0, 1)
                    local appearK = k * k * (3 - 2 * k)
                    local pop = wordPop and (1 + 0.55 * (1 - k)) or 1
                    local a = appearK * sl.alpha * lyricOp
                    local sung
                    if g.word then
                        --  a timed word fills glyph by glyph over its own length
                        local w = line.words[g.word]
                        local wp = math.clamp((pos - w.t) / math.max(w.e - w.t, 120), 0, 1)
                        sung = math.clamp(wp * w.n - g.within, 0, 1)
                    else
                        sung = math.clamp(progress * total - g.index, 0, 1)
                    end
                    local jx, jy = 0, 0
                    if wiggle then
                        jx = hash(g.index, frame, 2) * 1.6
                        jy = hash(g.index, frame, 3) * 3.2
                    end
                    label.Position = UDim2.fromOffset(g.cx + jx, g.cy + jy + (1 - appearK) * 8)
                    g.scale.Scale = pop
                    local color, alpha
                    if rainbow then
                        color = Color3.fromHSV(((g.index / math.max(total - 1, 1)) * 0.6 + rainbowPhase) % 1, 0.55, 1)
                        alpha = a
                    else
                        color = ink:Lerp(sungInk, sung)
                        alpha = a * (0.34 + 0.66 * sung)
                    end
                    label.TextColor3 = color
                    label.TextTransparency = 1 - alpha
                    label.TextStrokeTransparency = 1 - a * 0.5
                    if neon then
                        -- a neon sign: a white-hot core (it is what blooms) inside a black outline, so the glyphs stay
                        -- readable on a bright floor and the outline is not washed out by the bloom
                        local stroke = g.stroke
                        -- the core: half white, so the cover colour still shows
                        label.TextColor3 = color:Lerp(ink, 0.5)
                        label.TextTransparency = 1 - a * (0.6 + 0.4 * sung)
                        label.TextStrokeColor3 = Color3.new(0, 0, 0)
                        label.TextStrokeTransparency = 1 - a * 0.9
                        stroke.Color = Color3.new(0, 0, 0)
                        stroke.Thickness = g.glow * 1.3
                        stroke.Transparency = 1 - a * 0.9
                    elseif glow then
                        local stroke = g.stroke
                        stroke.Color = color
                        stroke.Thickness = g.glow
                        stroke.Transparency = 1 - a * (0.12 + 0.28 * sung)
                    else
                        g.stroke.Transparency = 1
                    end
                end
            end
            sl.tr.TextTransparency = showTr and (1 - sl.alpha * lyricOp * 0.8) or 1
            sl.tr.TextStrokeTransparency = showTr and (1 - sl.alpha * lyricOp * 0.5) or 1
        end

        --  Lyrics Over Enemies (config MusicLyrics.OverEnemies): the line being sung floats above the head of every living
        --  enemy of your round. It is the SAME animation as the 3D lyrics (a slot of its own per enemy, animateGlyphs), only
        --  placed above the head: drawn right in front of the camera on the way to the head, so the bloom reaches it, and
        --  scaled so it keeps its size on screen. Enemies = other team (TeamID) in your arena (EnvironmentID), same test as
        --  K.EnemyTeamHpBelowMine.
        local ENEMY_SCALE = 0.45            -- on-screen size of the canvas at 30 studs and 100 %
        local enemyLabels = {}              -- [Player] = { slot, id, index, lyrics }
        local enemyIds = 0
        local Players_ = game:GetService("Players")

        local function destroyEnemy(e)
            pcall(function() clearGlyphs(e.slot) end)
            pcall(function() e.slot.sgui:Destroy(); e.slot.part:Destroy() end)
        end
        local function enemyClear()
            for player, e in enemyLabels do
                destroyEnemy(e)
                enemyLabels[player] = nil
            end
        end
        local function isEnemyOf(me, player)
            if player == me then return false end
            local env = me:GetAttribute("EnvironmentID")
            if env == nil or player:GetAttribute("EnvironmentID") ~= env then return false end
            local mine, theirs = me:GetAttribute("TeamID"), player:GetAttribute("TeamID")
            if mine ~= nil and theirs ~= nil then return mine ~= theirs end
            return not (me.Team ~= nil and player.Team ~= nil and me.Team == player.Team)
        end
        local function updateEnemyLyrics(s, on, accent, dt)
            local camera = workspace.CurrentCamera
            local me = Players_.LocalPlayer
            if not (on and s.OverEnemies == true and state.hasSong and state.lyrics ~= nil and camera ~= nil and me ~= nil) then
                if next(enemyLabels) ~= nil then enemyClear() end
                return
            end
            local pos = positionMs(s.Offset or 0)
            local index, line = currentLine(pos)
            local lyrics = state.lyrics
            local nextLine = index and lyrics[index + 1] or nil
            local range = math.clamp(s.EnemyRange or 150, 10, 1000)
            local height = s.EnemyHeight or 2.5
            local sizeMul = math.clamp((s.EnemySize or 100) / 100, 0.3, 3)
            local fadeStep = math.min(1, dt / 0.4)
            local cf = camera.CFrame
            local camPos = cf.Position
            local NEAR_E = 0.6
            local st = lyricStyle(s, accent)
            local neonBright = st.neon and math.clamp(s.EnemyGlow or 3, 1, 12) or 1
            --  studs per pixel at NEAR_E from the camera (the canvas keeps its pixel size on screen)
            local studsPerPx = 2 * NEAR_E * math.tan(math.rad(camera.FieldOfView) / 2) / math.max(camera.ViewportSize.Y, 1)

            local seen = {}
            local shown = 0 -- enemy lines on screen: the 3D lyrics step aside while there are any (one copy of the line only)
            for _, player in Players_:GetPlayers() do
                local head
                if isEnemyOf(me, player) then
                    local character = player.Character
                    local humanoid = character and character:FindFirstChildOfClass("Humanoid")
                    if humanoid ~= nil and humanoid.Health > 0 then
                        head = character:FindFirstChild("Head") or character:FindFirstChild("HumanoidRootPart")
                    end
                end
                if head ~= nil and head:IsA("BasePart") then
                    seen[player] = true
                    local e = enemyLabels[player]
                    if e == nil then
                        enemyIds += 1
                        e = { slot = newSlot(), id = enemyIds, index = nil, lyrics = nil }
                        enemyLabels[player] = e
                    end
                    local sl = e.slot
                    if e.index ~= index or e.lyrics ~= lyrics then -- a new line
                        e.index, e.lyrics = index, lyrics
                        setSlotLine(sl, line, nextLine, 0)
                        sl.alpha = 0
                        sl.target = (line and line.text ~= "") and 1 or 0
                    end
                    if sl.alpha < sl.target then sl.alpha = math.min(sl.target, sl.alpha + fadeStep)
                    elseif sl.alpha > sl.target then sl.alpha = math.max(sl.target, sl.alpha - fadeStep) end

                    --  where the line goes: above the head, but drawn NEAR_E studs in front of the camera on the way there
                    local anchor = head.Position + Vector3.new(0, height, 0)
                    local toAnchor = anchor - camPos
                    local adist = toAnchor.Magnitude
                    local inView = adist <= range and adist > 0.5 and toAnchor:Dot(cf.LookVector) > 0.1 * adist
                    local visible = sl.alpha > 0.01 and sl.line ~= nil and inView
                    put(sl.sgui, "Enabled", visible)
                    if visible then
                        shown += 1
                        --  Neon Glow: part of the scene (so the bloom reaches it) instead of drawn over everything, like the 3D lyrics
                        put(sl.sgui, "AlwaysOnTop", not st.neon)
                        put(sl.sgui, "Brightness", neonBright)
                        --  about the same size on screen at 30 studs, bigger when close, smaller when far
                        local dist = math.max((head.Position - camPos).Magnitude, 1)
                        local k = ENEMY_SCALE * math.clamp(30 / dist, 0.55, 1.3) * sizeMul
                        local pw, ph = CANVAS_W * studsPerPx * k, CANVAS_H * studsPerPx * k
                        --  the line sits a bit above the middle of the canvas: put a point 62 % down on the anchor
                        local center = camPos + toAnchor / adist * NEAR_E + cf.UpVector * (ph * 0.12)
                        sl.part.Size = Vector3.new(pw, ph, 0.05)
                        sl.part.CFrame = CFrame.lookAt(center, center - cf.LookVector, cf.UpVector)
                        if sl.part.Parent ~= camera then sl.part.Parent = camera end
                        animateGlyphs(sl, pos, st)
                    end
                end
            end
            for player, e in enemyLabels do
                if not seen[player] then
                    destroyEnemy(e)
                    enemyLabels[player] = nil
                end
            end
            return shown
        end

        --  Floor Reflection: the line mirrored in the floor under it. The mirror image is a second, vertically flipped
        --  copy of the slot's plate (a SurfaceGui seen from behind is the flipped picture), built only while the setting is
        --  on, with the glyphs copied from the real ones every frame (so it is always the same animation), fainter the
        --  farther it is from the floor.
        local floorParams = RaycastParams.new()
        floorParams.RespectCanCollide = true
        local DOWN = Vector3.new(0, -300, 0)
        local function findFloor(from, camPos)
            local hit = workspace:Raycast(Vector3.new(from.X, math.max(from.Y, camPos.Y) + 0.5, from.Z), DOWN, floorParams)
            if hit == nil or hit.Normal.Y < 0.5 then hit = workspace:Raycast(camPos, DOWN, floorParams) end
            if hit ~= nil and hit.Normal.Y >= 0.5 then return hit.Position.Y end
            return nil
        end
        local function ensureMirror(sl)
            if sl.msgui ~= nil then return end
            sl.mpart = create("Part", {
                Name = HttpService:GenerateGUID(false),
                Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
                Transparency = 1, Size = Vector3.new(PART_W, PART_H, 0.05),
            })
            sl.msgui = create("SurfaceGui", {
                Name = HttpService:GenerateGUID(false),
                Face = Enum.NormalId.Front,
                SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
                CanvasSize = Vector2.new(CANVAS_W, CANVAS_H),
                AlwaysOnTop = true, LightInfluence = 0, ResetOnSpawn = false, Enabled = false,
                Adornee = sl.mpart, Parent = K.hudParent(),
            })
            sl.mtr = sl.tr:Clone()
            sl.mtr.Parent = sl.msgui
        end
        local function dropMirror(sl)
            if sl.msgui == nil then return end
            for _, g in sl.glyphs do
                if g.mlabel ~= nil then g.mlabel:Destroy(); g.mlabel = nil end
            end
            pcall(function() sl.msgui:Destroy(); sl.mpart:Destroy() end)
            sl.msgui, sl.mpart, sl.mtr = nil, nil, nil
        end
        local function hideMirror(sl, floorOn)
            if sl.msgui == nil then return end
            if floorOn then put(sl.msgui, "Enabled", false) else dropMirror(sl) end
        end
        --  the floor under a point (sl.floorY; nil = none found), asked about 8 times a second and eased
        local function updateFloor(sl, from, camera, camPos)
            local now = os.clock()
            if sl.floorAt ~= nil and now - sl.floorAt <= 0.12 then return end
            sl.floorAt = now
            local filter = { camera }
            if localPlayer ~= nil and localPlayer.Character ~= nil then table.insert(filter, localPlayer.Character) end
            floorParams.FilterDescendantsInstances = filter
            local y = findFloor(from, camPos)
            if y == nil then
                sl.floorY = nil
            elseif sl.floorY == nil or math.abs(sl.floorY - y) > 6 then
                sl.floorY = y
            else
                sl.floorY += (y - sl.floorY) * 0.5
            end
        end
        --  trueCF / trueSize: where the real plate is in the world (before the Neon Glow shrink towards the camera)
        local function reflectSlot(sl, s, camera, camPos, trueCF, trueSize, neon, wallPinned, brightness)
            local fy = sl.floorY
            if fy == nil then return false end
            local h = sl.pos.Y - fy
            if h < 0.15 then return false end -- the line is under the floor: nothing to mirror
            ensureMirror(sl)
            local strength = math.clamp((s.ReflectionStrength or 35) / 100, 0.05, 1) * math.clamp(1 - h / 14, 0.2, 1)

            --  the mirror plate: the real one flipped over the floor (the picture is seen from behind, so it comes out flipped)
            local R, U = trueCF.RightVector, trueCF.UpVector
            local mp = Vector3.new(sl.pos.X, 2 * fy - sl.pos.Y, sl.pos.Z)
            local mcf = CFrame.fromMatrix(mp, Vector3.new(R.X, -R.Y, R.Z), Vector3.new(U.X, -U.Y, U.Z))
            local size = trueSize
            if neon and not wallPinned then -- same trick as the line: drawn right in front of the camera, so the bloom reaches it
                local toward = mp - camPos
                local d = toward.Magnitude
                if d > NEAR_DIST * 1.5 then
                    local k = NEAR_DIST / d
                    size = trueSize * k
                    mcf = mcf.Rotation + (camPos + toward * k)
                end
            end
            local sg = sl.msgui
            put(sg, "Enabled", true)
            put(sg, "Brightness", brightness)
            put(sg, "AlwaysOnTop", (not neon) or wallPinned) -- a plate under the floor can only be seen on top of it
            sl.mpart.Size = size
            sl.mpart.CFrame = mcf
            if sl.mpart.Parent ~= camera then sl.mpart.Parent = camera end

            --  the glyphs: copied from the real ones, fainter the higher they are on the plate (= the farther from the floor)
            for _, g in sl.glyphs do
                local m, label = g.mlabel, g.label
                if m == nil then
                    m = label:Clone()
                    m.Parent = sg
                    g.mlabel = m
                    g.mscale = m:FindFirstChildOfClass("UIScale")
                    g.mstroke = m:FindFirstChildOfClass("UIStroke")
                end
                local stroke = g.stroke
                if not (label.TextTransparency >= 1 and stroke.Transparency >= 1 and m.TextTransparency >= 1) then
                    local f = strength * (0.3 + 0.7 * (g.cy / CANVAS_H))
                    put(m, "Position", label.Position)
                    put(m, "TextColor3", label.TextColor3)
                    put(m, "TextStrokeColor3", label.TextStrokeColor3)
                    put(m, "TextTransparency", 1 - (1 - label.TextTransparency) * f)
                    put(m, "TextStrokeTransparency", 1 - (1 - label.TextStrokeTransparency) * f)
                    put(g.mscale, "Scale", g.scale.Scale)
                    put(g.mstroke, "Color", stroke.Color)
                    put(g.mstroke, "Thickness", stroke.Thickness)
                    put(g.mstroke, "Transparency", 1 - (1 - stroke.Transparency) * f)
                end
            end
            local tr, mtr = sl.tr, sl.mtr
            put(mtr, "Text", tr.Text)
            put(mtr, "TextSize", tr.TextSize)
            put(mtr, "Size", tr.Size)
            put(mtr, "TextTransparency", 1 - (1 - tr.TextTransparency) * strength * 0.5)
            put(mtr, "TextStrokeTransparency", 1 - (1 - tr.TextStrokeTransparency) * strength * 0.5)
            return true
        end

        local update = LPH_NO_VIRTUALIZE(function(dt)
            local s = settings()
            local on = s ~= nil and s.Enabled == true
            local accent = accentColor(s, dt)

            --  HUD
            local island = s ~= nil and s.HudStyle == "Island"
            local showHud = on and s.Hud ~= false and not island and (state.hasSong or not state.online)
            put(root, "Visible", showHud)
            updateIsland(s, on and s.Hud ~= false and island, accent, dt)
            if showHud then
                put(hudScale, "Scale", (s.Scale or 100) / 100)
                if not drag.dragging then
                    put(root, "Position", UDim2.fromScale((s.PosX or 2) / 100, (s.PosY or 40) / 100))
                end
                put(barFill, "BackgroundColor3", accent)
                local showCover = s.Cover ~= false and state.hasSong and state.cover ~= nil and state.coverKey == state.key
                put(coverFrame, "Visible", s.Cover ~= false)
                put(coverImage, "Image", showCover and state.cover or "")
                if state.hasSong then
                    put(hudTitle, "Text", state.title)
                    put(hudArtist, "Text", state.artist .. (state.album ~= "" and (" - " .. state.album) or ""))
                    local pos = positionMs(0)
                    put(barFill, "Size", UDim2.fromScale(state.duration > 0 and math.clamp(pos / (state.duration * 1000), 0, 1) or 0, 1))
                    put(hudTime, "Text", clockText(pos / 1000) .. " / " .. clockText(state.duration) .. "   " .. state.status)
                    local _, line = currentLine(positionMs(s.Offset or 0))
                    local lyricText = line and line.text or ""
                    if lyricText == "" then
                        lyricText = state.lyricsState == "loading" and "..." or (state.lyricsState == "missing" and "no lyrics found" or "")
                    end
                    put(hudLine, "Text", lyricText)
                else
                    put(hudTitle, "Text", "Music Lyrics")
                    put(hudArtist, "Text", state.status)
                    put(barFill, "Size", UDim2.fromScale(0, 1))
                    put(hudTime, "Text", "Start NowPlaying.exe and play a song")
                    put(hudLine, "Text", "")
                end
            end
            if showHud then
                put(cardPlay, "Text", state.paused and "\226\150\182" or "") -- ▶ (paused) or the drawn bars (playing)
                put(cardPlay, "TextColor3", accent)
                for _, bar in cardPauseBars do
                    put(bar, "Visible", not state.paused)
                    put(bar, "BackgroundColor3", accent)
                end
            end
            if showHud and m3Wave then
                cardWave.update(barFill.Size.X.Scale, accent, LINE, 0, state.hasSong and not state.paused, dt)
            else
                cardWave.hide()
            end

            --  Lyrics Over Enemies (independent of the 3D lyrics below)
            local enemyShown = 0
            if s ~= nil then enemyShown = updateEnemyLyrics(s, on, accent, dt) or 0 end

            --  3D lyrics
            local camera = workspace.CurrentCamera
            local show3d = on and s.Lyrics3D ~= false and state.hasSong and state.lyrics ~= nil and camera ~= nil and enemyShown == 0
            if not show3d then
                for _, sl in slots do
                    put(sl.sgui, "Enabled", false)
                    hideMirror(sl, false)
                end
                shownIndex, shownLyrics = nil, nil
                --  3D lyrics off: the bloom is only for the enemy lyrics, when they are neon too
                syncBloom(s, on and s.OverEnemies == true and s.NeonGlow == true and s.LyricsBloom ~= false and state.hasSong and state.lyrics ~= nil)
                return
            end

            local pos = positionMs(s.Offset or 0)
            local index, line = currentLine(pos)
            if index ~= shownIndex or state.lyrics ~= shownLyrics then
                --  a new line: the old one fades out where it is, the new one shows up at a random spread around the view
                slots[active].target = 0
                active = active == 1 and 2 or 1
                local new = slots[active]
                setSlotLine(new, line, index and state.lyrics[index + 1] or nil, s.Spread or 20)
                new.alpha = 0
                new.target = (line and line.text ~= "") and 1 or 0
                shownIndex, shownLyrics = index, state.lyrics
            end

            local sizeMul = (s.Size or 100) / 100
            local st = lyricStyle(s, accent)
            local neon = st.neon
            local follow = s.Follow ~= false
            local floorOn = s.FloorReflection == true
            syncBloom(s, neon and s.LyricsBloom ~= false)
            local fadeStep = math.min(1, dt / 0.4)
            local followStep = 1 - math.exp(-dt / 0.09)
            local cf = camera.CFrame
            local camPos = cf.Position

            --  Stick To Walls: ONE wall for both lines (the one straight ahead, level: a downward look would hit the floor
            --  first); a line's own spread then moves it along that wall, at the same angle it would have in the air
            local wallHit
            if s.WallMount == true then
                local filter = { camera }
                if localPlayer ~= nil and localPlayer.Character ~= nil then table.insert(filter, localPlayer.Character) end
                wallParams.FilterDescendantsInstances = filter
                local look = cf.LookVector
                local level = Vector3.new(look.X, 0, look.Z)
                if level.Magnitude > 0.05 then
                    local hit = workspace:Raycast(camPos, level.Unit * ((s.Distance or 14) * 4), wallParams)
                    if hit ~= nil and math.abs(hit.Normal.Y) < 0.6 then wallHit = hit end
                end
            end

            for _, sl in slots do
                --  fade (0.4 s, linear)
                if sl.alpha < sl.target then sl.alpha = math.min(sl.target, sl.alpha + fadeStep)
                elseif sl.alpha > sl.target then sl.alpha = math.max(sl.target, sl.alpha - fadeStep) end

                local visible = sl.alpha > 0.01 and sl.line ~= nil
                put(sl.sgui, "Enabled", visible)
                local brightness = neon and math.clamp(s.NeonLevel or 1.2, 1, 12) or 1
                put(sl.sgui, "Brightness", brightness)
                local reflected = false
                -- Roblox draws an AlwaysOnTop gui after the post effects, so Bloom (the game's or the hub's) never touches it:
                -- with Neon Glow on the lyrics are part of the scene instead, where something closer (the weapon, a wall)
                -- would cover them. A floating line is drawn right in front of the camera, so nothing covers it; a line pasted on
                -- a wall cannot be, so it is drawn on top only while it is covered, and in the scene (with the bloom) the
                -- rest of the time; a short hold keeps it from flickering at the edge of the weapon.
                local onTop = not neon
                if neon and sl.wallPinned == true and sl.alpha > 0.01 and sl.pos ~= nil then
                    local filter = { camera }
                    if localPlayer ~= nil and localPlayer.Character ~= nil then table.insert(filter, localPlayer.Character) end
                    occParams.FilterDescendantsInstances = filter
                    local toward = sl.pos - camera.CFrame.Position
                    local hit = workspace:Raycast(camera.CFrame.Position, toward, occParams)
                    local now = os.clock()
                    if hit ~= nil and hit.Distance < toward.Magnitude - 0.3 then sl.coveredAt = now end
                    onTop = sl.coveredAt ~= nil and now - sl.coveredAt < 0.3
                end
                put(sl.sgui, "AlwaysOnTop", onTop)
                if visible then
                    --  placement: in front of the camera, turned by the line's own spread, nudged by the offsets
                    local base = cf * CFrame.Angles(math.rad(sl.pitch), math.rad(sl.yaw), 0)
                    local distance = s.Distance or 14
                    local target = (base * CFrame.new(0, 0, -distance)).Position
                        + cf.RightVector * (s.OffsetX or 0) + cf.UpVector * (s.OffsetY or -2.5)
                    --  pasted on the wall: when a line appears it is put on the wall in front of you, facing out of it, at its
                    --  own size (it looks smaller the farther the wall is), and it stays THERE whichever way you turn; with no
                    --  wall at that moment the line floats in front of the camera as usual
                    --  Floor Reflection: the line floats at least ReflectionHeight above the floor (a pasted one stays where it is)
                    if floorOn and s.WallMount ~= true then
                        updateFloor(sl, target, camera, camPos)
                        if sl.floorY ~= nil then
                            target = Vector3.new(target.X, math.max(target.Y, sl.floorY + (s.ReflectionHeight or 1.5)), target.Z)
                        end
                    end
                    local wallNormal
                    local trueCF, trueSize -- the plate where it really is (the reflection mirrors this one)
                    if s.WallMount == true then
                        if sl.locked == nil then
                            if wallHit ~= nil then
                                local n = wallHit.Normal
                                local along = Vector3.yAxis:Cross(n)
                                local reach = wallHit.Distance
                                sl.locked = {
                                    pos = wallHit.Position + n * 0.08
                                        + along * ((s.OffsetX or 0) - math.tan(math.rad(sl.yaw)) * reach) -- a positive yaw turns left
                                        + Vector3.yAxis * ((s.OffsetY or -2.5) + math.tan(math.rad(sl.pitch)) * reach),
                                    normal = n,
                                }
                            else
                                sl.locked = false
                            end
                        end
                        if sl.locked then
                            target = sl.locked.pos
                            wallNormal = sl.locked.normal
                        end
                    else
                        sl.locked = nil
                    end
                    if wallNormal ~= nil then
                        sl.pos = target
                    elseif sl.pos == nil then
                        sl.pos = target
                    elseif follow then
                        sl.pos = sl.pos:Lerp(target, followStep)
                    end
                    sl.wallPinned = wallNormal ~= nil
                    if wallNormal ~= nil then
                        sl.part.Size = Vector3.new(PART_W * sizeMul, PART_H * sizeMul, 0.05)
                        sl.part.CFrame = CFrame.lookAt(sl.pos, sl.pos + wallNormal)
                        trueSize, trueCF = sl.part.Size, sl.part.CFrame
                    else
                        --  Neon Glow, a floating line: it is drawn right in front of the camera (closer than the weapon and
                        --  any wall) and scaled down by the same factor, so it looks exactly the same size and place on
                        --  screen but nothing can cover it, and it stays part of the scene, so the bloom reaches it
                        local toLine = sl.pos - camPos
                        local dist = toLine.Magnitude
                        local k = (neon and dist > NEAR_DIST * 1.5) and NEAR_DIST / dist or 1
                        sl.part.Size = Vector3.new(PART_W * sizeMul * k, PART_H * sizeMul * k, 0.05 * k)
                        sl.part.CFrame = CFrame.lookAt(camPos + toLine * k, camPos)
                        trueSize = Vector3.new(PART_W * sizeMul, PART_H * sizeMul, 0.05)
                        trueCF = CFrame.lookAt(sl.pos, camPos)
                    end
                    if sl.part.Parent ~= camera then sl.part.Parent = camera end

                    animateGlyphs(sl, pos, st)
                    if floorOn and trueCF ~= nil then
                        if s.WallMount == true then updateFloor(sl, sl.pos, camera, camPos) end
                        reflected = reflectSlot(sl, s, camera, camPos, trueCF, trueSize, neon, wallNormal ~= nil, brightness)
                    end
                end
                if not reflected then hideMirror(sl, floorOn) end
            end
        end)

        local conn = K.track(RunService.RenderStepped:Connect(function(dt)
            local ok, err = pcall(update, dt)
            if not ok and not K.__musWarned then
                K.__musWarned = true
                KQ("[Kicia Music] " .. tostring(err))
            end
        end))
        K.onUnload(function()
            alive = false
            pcall(function() conn:Disconnect() end)
            if bloom ~= nil then pcall(function() bloom:Destroy() end) end
            for _, sl in slots do
                pcall(function() sl.part:Destroy() end)
                pcall(function() sl.sgui:Destroy() end)
                pcall(dropMirror, sl)
            end
            pcall(enemyClear)
            pcall(function() gui:Destroy() end)
            local delfile_ = K.fn("delfile")
            if delfile_ then
                for _, path in coverFiles do pcall(delfile_, path) end
            end
        end)
    end
end
task.defer(function()
    local ok, err = pcall(K.StartMusic)
    if not ok then KQ("[Kicia Music] could not start: " .. tostring(err)) end
end)
if openStandaloneMenu ~= nil then openStandaloneMenu() end
end
