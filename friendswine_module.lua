--==========================================================================
--  Friendswine: the "friends wine" doll of NeoRaven (module render/Friendswine, JellyAnimation), local only.
--  Every player in range is hidden on YOUR screen only (LocalTransparencyModifier) and drawn again as a copy of the
--  character that is squashed around the feet, widened and spun with the doll's keyframes: five keys per 0.91667 s
--  loop (squash 0-1-0-1-0, smoothstep between them), exactly one full turn per loop.
--==========================================================================
do -- FRIENDSWINE
    --  The menu page (Visuals > Friendswine): K.BuildFriendswinePage(grid) is called where the Visuals pages are created.
    K.BuildFriendswinePage = function(grid)
        local doll = grid:AddSection({ Title = "Friendswine", Side = "left" })
        local function F(...) return { "Friendswine", ... } end
        doll:AddToggle({ Label = "Friendswine", Tooltip = "The friends wine doll of NeoRaven: the players around you bounce like jelly (squash, widen) and spin once per bounce. Only what you see changes: nothing is sent to the game or the server.", Config = F("Enabled") })
        doll:AddSlider({ Label = "Doll Compression (%)", Min = 0, Max = 90, Step = 5, Config = F("Compression") })
        doll:AddSlider({ Label = "Doll Width (%)", Min = 0, Max = 200, Step = 5, Config = F("Width") })
        doll:AddSlider({ Label = "Doll Rotate Speed", Min = 0, Max = 4, Step = 0.25, Config = F("RotateSpeed") })
        doll:AddSlider({ Label = "Doll Range (studs)", Min = 10, Max = 300, Step = 5, Config = F("Range") })
        doll:AddToggle({ Label = "Doll Players", Tooltip = "The other players", Config = F("Players") })
        doll:AddToggle({ Label = "Doll Dummies", Tooltip = "Dummies and NPCs: every character that is not a player", Config = F("Mobs") })
        doll:AddToggle({ Label = "Doll Self", Tooltip = "Your own character too (seen from behind; in first person it stays as it is)", Config = F("Self") })
        doll:AddToggle({ Label = "Doll Music", Tooltip = "Plays workspace/jelly_music.mp3 in a loop, if you put that file there, and bounces to it", Config = F("Music") })
        doll:AddSlider({ Label = "Doll Volume (%)", Min = 0, Max = 100, Step = 5, Config = F("Volume") })
    end

    local started = false
    K.StartFriendswine = function()
        if started then return end
        started = true
        local RunService = game:GetService("RunService")
        local Players = game:GetService("Players")
        local SoundService = game:GetService("SoundService")
        local HttpService = game:GetService("HttpService")
        local config = tbl17.bG()
        local localPlayer = Players.LocalPlayer
        local alive = true

        local function settings()
            local s = config.Data and config.Data.Friendswine
            return type(s) == "table" and s or nil
        end

        --  the doll's curve (JellyAnimation)
        local LENGTH = 0.91667
        local TIMES = { 0, 0.25, 0.45833, 0.70833, LENGTH }
        local VALUES = { 0, 1, 0, 1, 0 }
        local function squashAt(seconds)
            local t = math.max(0, seconds) % LENGTH
            local i = 1
            while i < #TIMES - 1 and t > TIMES[i + 1] do i += 1 end
            local k = (t - TIMES[i]) / (TIMES[i + 1] - TIMES[i])
            return VALUES[i] + (VALUES[i + 1] - VALUES[i]) * k * k * (3 - 2 * k)
        end

        --  clock: wall clock, anchored to the song's position while the song plays (re-anchored when they disagree by
        --  more than a second: start, loop, seek), so the bounce lands on the beat of the doll's song
        local clock0 = os.clock()
        local anchored = false
        local sound = nil
        local soundWanted = false
        --  the doll's song (jelly_music.mp3 of NeoRaven, 56 s): the workspace copy is used; with none there it is
        --  downloaded once, when Doll Music is first switched on
        local SONG_FILE = "jelly_music.mp3"
        local SONG_URL = "https://raw.githubusercontent.com/Matr1ze/NeoRaven/main/src/main/resources/assets/clickgui/sounds/jelly_music.mp3"
        local SONG_SIZE = 1351191
        local downloading, songFailedAt, lastSongCheck = false, -1e9, 0
        local function downloadSong()
            local request = K.fn("request") or K.fn("http_request") or (syn and syn.request) or request or http_request
            local wrf = K.fn("writefile")
            if type(request) ~= "function" or wrf == nil then
                pcall(K.Log, "music", "Doll Music: this executor has no request() / writefile(), put jelly_music.mp3 in the workspace by hand")
                return false
            end
            local ok, res = pcall(request, { Url = SONG_URL, Method = "GET" })
            local body = ok and type(res) == "table" and res.StatusCode == 200 and res.Body or nil
            if type(body) ~= "string" then
                pcall(K.Log, "music", "Doll Music: the song could not be downloaded (" .. tostring(ok and type(res) == "table" and res.StatusCode or res) .. ")")
                return false
            end
            --  some executors decode the body as Latin-1 and encode it again as UTF-8: undo that when it gives the right size
            if #body ~= SONG_SIZE and string.find(body, "[\194\195]") and utf8.len(body) then
                local chars, n, good = {}, 0, true
                for _, cp in utf8.codes(body) do
                    if cp > 255 then good = false break end
                    n += 1
                    chars[n] = string.char(cp)
                end
                if good then
                    local fixed = table.concat(chars)
                    if #fixed == SONG_SIZE then body = fixed end
                end
            end
            local header = string.sub(body, 1, 3)
            if #body < 100000 or not (header == "ID3" or string.byte(header, 1) == 255) then
                pcall(K.Log, "music", "Doll Music: the downloaded file is not an mp3, not saved")
                return false
            end
            local wrote = pcall(wrf, SONG_FILE, body)
            if wrote then pcall(K.Log, "music", "Doll Music: " .. SONG_FILE .. " downloaded (" .. #body .. " bytes)") end
            return wrote
        end
        local function now(s)
            if sound ~= nil and sound.IsPlaying and sound.TimePosition > 0 then
                local at = os.clock() - sound.TimePosition
                if not anchored or math.abs((os.clock() - clock0) - sound.TimePosition) > 1 then
                    clock0 = at
                    anchored = true
                end
            else
                anchored = false
            end
            return os.clock() - clock0
        end
        local function syncMusic(s)
            local want = s ~= nil and s.Enabled == true and s.Music == true
            if want and sound == nil and not downloading and os.clock() - lastSongCheck >= 1 then
                lastSongCheck = os.clock()
                local isf, gca = K.fn("isfile"), K.fn("getcustomasset") or K.fn("getsynasset")
                if isf ~= nil and gca ~= nil then
                    if isf(SONG_FILE) then
                        local ok, asset = pcall(gca, SONG_FILE)
                        if ok and asset ~= nil then
                            sound = Instance.new("Sound")
                            sound.Name = HttpService:GenerateGUID(false)
                            sound.Looped = true
                            sound.SoundId = asset
                            sound.Parent = SoundService
                        end
                    elseif os.clock() - songFailedAt > 60 then
                        --  no song in the workspace yet: fetch it once (and again a minute after a failure)
                        downloading = true
                        task.spawn(function()
                            local ok = downloadSong()
                            downloading = false
                            if not ok then songFailedAt = os.clock() end
                        end)
                    end
                end
            end
            if sound ~= nil then
                if want then
                    sound.Volume = math.clamp((s.Volume or 50) / 100, 0, 1)
                    if not sound.IsPlaying then sound:Play() end
                elseif sound.IsPlaying then
                    sound:Stop()
                end
            end
            if not want then soundWanted = false end
        end

        --  dolls ----------------------------------------------------------------------------------------------------
        local folder = nil
        local dolls = {} -- [character] = { model, pairs = { { o = original part, c = copy, ltm = its LocalTransparencyModifier } }, count, hum, hrp }
        local function getFolder()
            local cam = workspace.CurrentCamera
            if cam == nil then return nil end
            if folder == nil or folder.Parent ~= cam then
                if folder ~= nil then pcall(function() folder:Destroy() end) end
                folder = Instance.new("Folder")
                folder.Name = HttpService:GenerateGUID(false)
                folder.Parent = cam
            end
            return folder
        end

        local function removeDoll(char)
            local d = dolls[char]
            if d == nil then return end
            dolls[char] = nil
            for _, pr in d.pairs do
                pcall(function()
                    pr.o.LocalTransparencyModifier = pr.ltm
                    if pr.t0 ~= nil then pr.o.Transparency = pr.t0 end
                end)
            end
            pcall(function() d.model:Destroy() end)
        end
        local function clearDolls()
            for char in dolls do removeDoll(char) end
        end

        local STRIP = { "LuaSourceContainer", "JointInstance", "Sound", "ParticleEmitter", "Trail", "Beam", "BillboardGui", "Highlight", "ForceField", "Light" }
        local function buildDoll(char, hum, hrp)
            local f = getFolder()
            if f == nil then return nil end
            local wasArchivable = char.Archivable
            if not wasArchivable then pcall(function() char.Archivable = true end) end
            local ok, model = pcall(function() return char:Clone() end)
            if not wasArchivable then pcall(function() char.Archivable = false end) end
            if not ok or model == nil then return nil end
            local list = {}
            local function pairUp(o, c)
                local pool = {}
                for _, ch in c:GetChildren() do
                    local key = ch.ClassName .. "|" .. ch.Name
                    local q = pool[key]
                    if q == nil then q = {}; pool[key] = q end
                    table.insert(q, ch)
                end
                for _, oc in o:GetChildren() do
                    local q = pool[oc.ClassName .. "|" .. oc.Name]
                    local cc = q ~= nil and table.remove(q, 1) or nil
                    if cc ~= nil then
                        if oc:IsA("BasePart") then table.insert(list, { o = oc, c = cc, ltm = oc.LocalTransparencyModifier }) end
                        pairUp(oc, cc)
                    end
                end
            end
            pairUp(char, model)
            local count = #char:GetDescendants()
            if #list == 0 then
                model:Destroy()
                return nil
            end
            for _, inst in model:GetDescendants() do
                for _, class in STRIP do
                    if inst:IsA(class) then
                        pcall(function() inst:Destroy() end)
                        break
                    end
                end
            end
            local copyHum = model:FindFirstChildOfClass("Humanoid")
            if copyHum ~= nil then
                pcall(function()
                    copyHum.EvaluateStateMachine = false
                    copyHum.RequiresNeck = false -- the neck joint of the copy is removed: do not let it "die" of that
                    copyHum.BreakJointsOnDeath = false
                    copyHum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
                    copyHum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
                end)
            end
            for _, pr in list do
                local c = pr.c
                c.Anchored = true
                c.CanCollide = false
                c.CanQuery = false
                c.CanTouch = false
                c.CastShadow = false
                c.Massless = true
                c.Transparency = pr.o.Transparency
            end
            model.Parent = f
            for _, pr in list do
                pr.o.LocalTransparencyModifier = 1
                if pr.o.LocalTransparencyModifier ~= 1 then -- refused: hide it with its Transparency
                    pr.t0 = pr.o.Transparency
                    pr.o.Transparency = 1
                end
            end
            return { model = model, pairs = list, count = count, hum = hum, hrp = hrp, at = os.clock() }
        end

        --  one frame of one doll: every copy part moved around the feet, scaled and turned
        local function pose(d, w, h, spin)
            local hrp, hum = d.hrp, d.hum
            local hp = hrp.Position
            local feetY
            if hum.RigType == Enum.HumanoidRigType.R15 then feetY = hp.Y - hrp.Size.Y / 2 - hum.HipHeight
            else feetY = hp.Y - 3 end
            local pivot = Vector3.new(hp.X, feetY, hp.Z)
            local turn = CFrame.Angles(0, spin, 0)
            for _, pr in d.pairs do
                local o, c = pr.o, pr.c
                if pr.t0 ~= nil then
                    if o.Transparency ~= 1 then o.Transparency = 1 end
                elseif o.LocalTransparencyModifier ~= 1 then
                    o.LocalTransparencyModifier = 1
                end
                local cf = o.CFrame
                local rel = cf.Position - pivot
                local pos = pivot + turn:VectorToWorldSpace(Vector3.new(rel.X * w, rel.Y * h, rel.Z * w))
                local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
                local sz = o.Size
                c.Size = Vector3.new(
                    sz.X * math.sqrt((r.X * w) ^ 2 + (r.Y * h) ^ 2 + (r.Z * w) ^ 2),
                    sz.Y * math.sqrt((u.X * w) ^ 2 + (u.Y * h) ^ 2 + (u.Z * w) ^ 2),
                    sz.Z * math.sqrt((l.X * w) ^ 2 + (l.Y * h) ^ 2 + (l.Z * w) ^ 2))
                c.CFrame = CFrame.new(pos) * (turn.Rotation * cf.Rotation)
            end
        end

        local lastScan = 0
        local failed = setmetatable({}, { __mode = "k" })
        local overlap = OverlapParams.new()
        --  one character: make / keep / refresh its doll
        local function consider(char, hum, hrp, isSelf, camPos, range, seen)
            local head = char:FindFirstChild("Head")
            if hum ~= nil and hrp ~= nil and hum.Health > 0 and (hrp.Position - camPos).Magnitude <= range
                and not (isSelf and head ~= nil and (head.Position - camPos).Magnitude < 2) then -- first person: leave it
                seen[char] = true
                local d = dolls[char]
                if d ~= nil and (d.count ~= #char:GetDescendants() or d.hrp ~= hrp or d.hum ~= hum) then
                    removeDoll(char) -- something was put on or taken off: copy again
                    d = nil
                end
                if d == nil then
                    if failed[char] == nil or os.clock() - failed[char] > 5 then
                        failed[char] = nil
                        d = buildDoll(char, hum, hrp)
                        dolls[char] = d
                        if d == nil then failed[char] = os.clock() end
                    end
                else
                    for _, pr in d.pairs do
                        local own = pr.t0 or pr.o.Transparency
                        if pr.t0 == nil and pr.o.LocalTransparencyModifier ~= 1 then pr.o.LocalTransparencyModifier = 1 end
                        if pr.c.Transparency ~= own then pr.c.Transparency = own end
                    end
                end
            end
        end
        --  the character (a model with a Humanoid) a part belongs to
        local function modelOf(p)
            local node = p.Parent
            for _ = 1, 5 do
                if node == nil or node == workspace then return nil end
                if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") ~= nil then return node end
                node = node.Parent
            end
            return nil
        end
        local function scan(s)
            local cam = workspace.CurrentCamera
            if cam == nil then return end
            local camPos = cam.CFrame.Position
            local range = math.clamp(s.Range or 80, 10, 300)
            local seen = {}
            for _, player in Players:GetPlayers() do
                local char = player.Character
                local isSelf = player == localPlayer
                if char ~= nil and char.Parent ~= nil and ((isSelf and s.Self == true) or (not isSelf and s.Players ~= false)) then
                    consider(char, char:FindFirstChildOfClass("Humanoid"), char:FindFirstChild("HumanoidRootPart"), isSelf, camPos, range, seen)
                end
            end
            if s.Mobs ~= false then -- dummies and NPCs: the characters that are not a player's, found around the camera
                overlap.FilterType = Enum.RaycastFilterType.Exclude
                overlap.FilterDescendantsInstances = { cam }
                local checked = {}
                for _, part in workspace:GetPartBoundsInRadius(camPos, range, overlap) do
                    local model = modelOf(part)
                    if model ~= nil and not checked[model] then
                        checked[model] = true
                        if Players:GetPlayerFromCharacter(model) == nil then
                            local hum = model:FindFirstChildOfClass("Humanoid")
                            local hrp = model:FindFirstChild("HumanoidRootPart") or (hum ~= nil and hum.RootPart) or model.PrimaryPart
                            consider(model, hum, hrp, false, camPos, range, seen)
                        end
                    end
                end
            end
            for char in dolls do
                if not seen[char] or char.Parent == nil then removeDoll(char) end
            end
        end

        local stepName = HttpService:GenerateGUID(false)
        RunService:BindToRenderStep(stepName, Enum.RenderPriority.Last.Value, function(dt)
            if not alive then return end
            local ok, err = pcall(function()
                local s = settings()
                syncMusic(s)
                if s == nil or s.Enabled ~= true then
                    if next(dolls) ~= nil then clearDolls() end
                    return
                end
                local t = os.clock()
                if t - lastScan >= 0.3 then
                    lastScan = t
                    scan(s)
                end
                if next(dolls) == nil then return end
                local seconds = now(s)
                local squash = squashAt(seconds)
                local h = 1 - math.clamp((s.Compression or 50) / 100, 0, 0.95) * squash
                local w = 1 + math.clamp((s.Width or 40) / 100, 0, 4) * squash
                local speed = s.RotateSpeed or 1
                local spin = speed > 0 and math.rad(360 * ((seconds * speed) % LENGTH) / LENGTH) or 0
                for char, d in dolls do
                    if char.Parent == nil or d.hrp.Parent == nil then
                        removeDoll(char)
                    else
                        pose(d, w, h, spin)
                    end
                end
            end)
            if not ok and not K.__fwWarned then
                K.__fwWarned = true
                KQ("[Kicia Friendswine] " .. tostring(err))
            end
        end)
        K.onUnload(function()
            alive = false
            pcall(function() RunService:UnbindFromRenderStep(stepName) end)
            pcall(clearDolls)
            if folder ~= nil then pcall(function() folder:Destroy() end) end
            if sound ~= nil then pcall(function() sound:Destroy() end) end
        end)
    end
end
task.defer(function()
    local ok, err = pcall(K.StartFriendswine)
    if not ok then KQ("[Kicia Friendswine] could not start: " .. tostring(err)) end
end)
