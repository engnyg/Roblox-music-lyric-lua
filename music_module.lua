--==========================================================================
--  Music Lyrics: a "now playing" HUD and 3D lyrics floating in the world.
--
--  Where the song comes from (works on iOS / Android / PC; set the variables BEFORE the script runs):
--
--   1. Last.fm (easiest on a phone; needs no program): scrobble Spotify to Last.fm (Spotify > Settings > Apps) and set
--          getgenv().KiciaLastfmUser = "<last.fm user name>"
--          getgenv().KiciaLastfmKey  = "<last.fm API key>"     (free: last.fm/api/account/create)
--      Last.fm knows the song but not the position or the pause state: the lyrics start counting when a new song is
--      seen (move them with "Lyric Offset"), and the song counts as playing until Last.fm stops reporting it.
--   2. Spotify Web API (exact position, pause state and the transport buttons; Premium for the buttons):
--          getgenv().KiciaSpotifyToken = "<OAuth token with user-read-currently-playing>"   (valid for 1 hour)
--   3. The Now Playing program on a PC (NowPlaying.exe next to this script, or the original
--      github.com/Widdit/now-playing-service). It reads Spotify (and most other players) through the Windows media
--      session (SMTC) and serves it on http://127.0.0.1:9863 :
--          GET /api/query           -> { player = { hasSong, isPaused, ... }, track = { title, author, album, duration } }
--          GET /api/query/progress  -> { progress = <milliseconds> }
--          GET /api/lyric           -> { hasLyric, lrc, hasTranslatedLyric, translatedLyric, ... }
--          GET /api/cover           -> the cover picture
--      getgenv().KiciaMusicHost replaces the address; a phone on the same Wi-Fi uses the PC's address, for example
--      "http://192.168.1.5:9863" (start NowPlaying.exe with --lan).
--  getgenv().KiciaMusicSource = "lastfm" | "spotify" | "nowplaying" forces one; otherwise the first of Spotify token,
--  Last.fm user + key, Now Playing is used. The lyrics come from the program, or from the public LRCLIB API
--  (lrclib.net, by title / artist; always for Last.fm and Spotify).
--
--  The 3D lyrics follow NeoRaven's WorldLyrics: every line is a block of single glyphs floating in front of the
--  camera. The glyphs appear one after the other (smooth fade, a small rise and a pop), wiggle at 8 fps, glow, turn
--  from dim to bright as they are sung, can be rainbow, and each new line shows up at a random spread around the
--  view; the old line fades out where it was. The translation sits under the line.
--  Settings: config.Data.MusicLyrics, menu: Visuals > Player ESP > Music Lyrics.
--==========================================================================
do -- MUS
    --  The menu page (Visuals > Music): K.BuildMusicPage(grid) is called where the Visuals pages are created.
    K.BuildMusicPage = function(grid)
        local function M(...) return { "MusicLyrics", ... } end

        local player = grid:AddSection({ Title = "Music Player", Side = "left" })
        local on = player:AddToggle({ Label = "Music Lyrics", Tooltip = "Shows the song you are playing and its lyrics. PC: NowPlaying.exe (127.0.0.1:9863). iOS / Android: set getgenv().KiciaLastfmUser + KiciaLastfmKey (Last.fm) or getgenv().KiciaSpotifyToken, or getgenv().KiciaMusicHost to your PC's address.", Config = M("Enabled") })
        player:AddColor({ Row = on.Row, Config = M("Color") })
        player:AddDropdown({ Label = "Player Style", Options = { "Card", "Island" }, Config = M("HudStyle") })
        player:AddToggle({ Label = "Player HUD", Tooltip = "Cover, title, artist, progress and the current line. Drag the card while the menu is open (on a phone use the Island style: tap it to open or close).", Config = M("Hud") })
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
        source:AddToggle({ Label = "Online Lyrics Fallback", Tooltip = "When the program finds no lyric, ask lrclib.net with the title and artist", Config = M("Fallback") })
        source:AddSlider({ Label = "Lyric Offset (ms)", Min = -3000, Max = 3000, Config = M("Offset") })
    end

    local started = false
    K.StartMusic = function()
        if started then return end
        started = true

        local RunService = game:GetService("RunService")
        local HttpService = game:GetService("HttpService")
        local TextService = game:GetService("TextService")
        local config = tbl17.bG()

        --  getgenv().<name> as a non-empty string, or nil
        local function genv(name)
            local ok, v = pcall(function() return getgenv()[name] end)
            if ok and type(v) == "string" and v ~= "" then return v end
            return nil
        end
        local DEFAULT_HOST = "http://127.0.0.1:9863"
        local HOST = genv("KiciaMusicHost") or DEFAULT_HOST
        if not string.find(HOST, "^%a+://") then HOST = "http://" .. HOST end
        HOST = string.gsub(HOST, "/+$", "")
        --  a phone / tablet has no mouse: the island opens with a tap instead of the mouse over it
        local touchOnly = (function()
            local uis = game:GetService("UserInputService")
            return uis.TouchEnabled and not uis.MouseEnabled
        end)()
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
            source = "nowplaying", -- "nowplaying" | "lastfm" | "spotify": where the song comes from
            coverUrl = nil,    -- address of the cover picture (Last.fm / Spotify; the program serves its own)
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
        local function httpCall(options)
            if type(httpRequest) ~= "function" then return nil, "this executor has no request()" end
            local ok, res = pcall(httpRequest, options)
            if not ok or type(res) ~= "table" then return nil, tostring(res) end
            return res
        end
        local function httpGet(url, binary, headers)
            local res, err = httpCall({ Url = url, Method = "GET", Headers = headers })
            if not res then return nil, err end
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

        --  song sources ------------------------------------------------------------------------------------------------
        --  Each poller returns nil, "reason" when the source could not be read, or a table:
        --      { hasSong = false }   or
        --      { hasSong, paused, title, artist, album, duration (seconds, 0 = unknown), posMs (nil = unknown), coverUrl }
        local function sourceName()
            local want = genv("KiciaMusicSource")
            if want then
                want = string.gsub(string.lower(want), "[^%a]", "")
                if want == "spotify" or want == "lastfm" or want == "nowplaying" then return want end
            end
            if genv("KiciaSpotifyToken") then return "spotify" end
            if genv("KiciaLastfmUser") and genv("KiciaLastfmKey") then return "lastfm" end
            return "nowplaying"
        end

        local function pollNowPlaying()
            local q, err = getJson(HOST .. "/api/query")
            if not q then return nil, err end
            local player, track = q.player, q.track
            if not (type(player) == "table" and player.hasSong == true and type(track) == "table") then
                return { hasSong = false }
            end
            local dur = tonumber(track.duration) or 0
            if dur > 36000 then dur /= 1000 end
            return {
                hasSong = true, paused = player.isPaused == true,
                title = tostring(track.title or ""), artist = tostring(track.author or ""), album = tostring(track.album or ""),
                duration = dur,
            }
        end

        --  Spotify Web API: GET /v1/me/player/currently-playing (exact position and pause state)
        local function pollSpotify()
            local token = genv("KiciaSpotifyToken")
            if not token then return nil, "set getgenv().KiciaSpotifyToken" end
            local res, err = httpCall({
                Url = "https://api.spotify.com/v1/me/player/currently-playing?additional_types=episode",
                Method = "GET", Headers = { Authorization = "Bearer " .. token },
            })
            if not res then return nil, err end
            if res.StatusCode == 204 then return { hasSong = false } end
            if res.StatusCode == 401 then return nil, "Spotify token expired or invalid" end
            if res.StatusCode == 429 then return nil, "Spotify rate limit" end
            if res.StatusCode ~= 200 or type(res.Body) ~= "string" then return nil, "HTTP " .. tostring(res.StatusCode) end
            local ok, data = pcall(HttpService.JSONDecode, HttpService, fixBody(res.Body))
            if not ok or type(data) ~= "table" or type(data.item) ~= "table" then return { hasSong = false } end
            local item = data.item
            local names = {}
            if type(item.artists) == "table" then
                for _, a in item.artists do
                    if type(a) == "table" and type(a.name) == "string" then table.insert(names, a.name) end
                end
            end
            if #names == 0 and type(item.show) == "table" and type(item.show.name) == "string" then names[1] = item.show.name end
            local album = type(item.album) == "table" and item.album or {}
            local images = type(album.images) == "table" and album.images or (type(item.images) == "table" and item.images or {})
            local image = images[2] or images[1] -- the 300 px one
            return {
                hasSong = true, paused = data.is_playing ~= true,
                title = tostring(item.name or ""), artist = table.concat(names, ", "), album = tostring(album.name or ""),
                duration = (tonumber(item.duration_ms) or 0) / 1000, posMs = tonumber(data.progress_ms),
                coverUrl = type(image) == "table" and type(image.url) == "string" and image.url or nil,
            }
        end

        --  Last.fm: user.getRecentTracks, the track flagged nowplaying (Last.fm has no position and no pause state)
        local LASTFM = "https://ws.audioscrobbler.com/2.0/?format=json&api_key="
        local LASTFM_NO_ART = "2a96cbd8b46e442fc41c2b86b821562f" -- the grey star Last.fm serves when it has no picture
        local lastfmKey, lastfmDuration = "", 0
        local function pollLastfm()
            local user, apiKey = genv("KiciaLastfmUser"), genv("KiciaLastfmKey")
            if not (user and apiKey) then return nil, "set getgenv().KiciaLastfmUser and KiciaLastfmKey" end
            local data, err = getJson(LASTFM .. HttpService:UrlEncode(apiKey) .. "&method=user.getrecenttracks&limit=1&user=" .. HttpService:UrlEncode(user))
            if not data then return nil, (err == "HTTP 403" or err == "HTTP 404") and "Last.fm: wrong user or API key" or err end
            local list = type(data.recenttracks) == "table" and data.recenttracks.track
            local track = type(list) == "table" and (list.name ~= nil and list or list[1]) or nil
            local attr = type(track) == "table" and track["@attr"]
            if type(attr) ~= "table" or attr.nowplaying ~= "true" then return { hasSong = false } end
            local artist = type(track.artist) == "table" and (track.artist["#text"] or track.artist.name) or track.artist
            local album = type(track.album) == "table" and track.album["#text"] or ""
            local title, artistText = tostring(track.name or ""), tostring(artist or "")
            local cover
            if type(track.image) == "table" then
                for i = #track.image, 1, -1 do -- small .. extralarge: take the biggest
                    local im = track.image[i]
                    local url = type(im) == "table" and im["#text"]
                    if type(url) == "string" and url ~= "" and not string.find(url, LASTFM_NO_ART, 1, true) then
                        cover = url
                        break
                    end
                end
            end
            local key = title .. "|" .. artistText
            if key ~= lastfmKey then -- the length of the song, asked once per song (0 when Last.fm does not know it)
                lastfmKey, lastfmDuration = key, 0
                local info = getJson(LASTFM .. HttpService:UrlEncode(apiKey) .. "&method=track.getInfo&autocorrect=1&artist="
                    .. HttpService:UrlEncode(artistText) .. "&track=" .. HttpService:UrlEncode(title))
                local ms = info and type(info.track) == "table" and tonumber(info.track.duration)
                if ms and ms > 0 then lastfmDuration = ms / 1000 end
            end
            return {
                hasSong = true, paused = false, title = title, artist = artistText, album = tostring(album or ""),
                duration = lastfmDuration, coverUrl = cover,
            }
        end
        local pollers = { nowplaying = pollNowPlaying, spotify = pollSpotify, lastfm = pollLastfm }
        local POLL_SECONDS = { spotify = 3, lastfm = 5 } -- Now Playing is polled about 3 times a second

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

        --  LRCLIB (lrclib.net): exact match by title / artist / length, then a search that takes the synced lyric whose
        --  length is closest (Spotify and Last.fm titles rarely match the database to the second)
        local function lrclibLyrics(title, artist, duration)
            local function url(x) return HttpService:UrlEncode(x) end
            local data = getJson("https://lrclib.net/api/get?artist_name=" .. url(artist) .. "&track_name=" .. url(title)
                .. (duration > 0 and ("&duration=" .. math.floor(duration + 0.5)) or ""))
            if data and type(data.syncedLyrics) == "string" and data.syncedLyrics ~= "" then return data end
            local list = getJson("https://lrclib.net/api/search?track_name=" .. url(title) .. "&artist_name=" .. url(artist))
            local best, bestDiff
            if type(list) == "table" then
                for _, item in list do
                    if type(item) == "table" and type(item.syncedLyrics) == "string" and item.syncedLyrics ~= "" then
                        local diff = duration > 0 and math.abs((tonumber(item.duration) or 0) - duration) or 0
                        if bestDiff == nil or diff < bestDiff then best, bestDiff = item, diff end
                    end
                end
            end
            if best and (duration <= 0 or bestDiff <= 8) then return best end
            return nil
        end

        local function fetchLyrics(key, title, artist, duration)
            state.lyricsState = "loading"
            state.lyrics = nil
            local source = state.source
            task.spawn(function()
                --  the program finds lyrics a few seconds after the song starts: ask a few times
                for _ = 1, (source == "nowplaying") and 6 or 0 do
                    if not alive or state.key ~= key then return end
                    local data = getJson(HOST .. "/api/lyric")
                    if data and data.hasLyric and type(data.lrc) == "string" and data.lrc ~= "" then
                        local lines = buildLyrics(data.lrc, data.hasTranslatedLyric and data.translatedLyric or "", data.lines)
                        if lines and state.key == key then
                            state.lyrics = lines
                            state.lyricsState = "ready"
                            return
                        end
                    end
                    task.wait(2)
                end
                if not alive or state.key ~= key then return end
                local s = settings()
                --  Last.fm and Spotify have no lyrics of their own: LRCLIB is the source, whatever the fallback toggle says
                if (source ~= "nowplaying" or (s and s.Fallback ~= false)) and title ~= "" then
                    local data = lrclibLyrics(title, artist, duration)
                    if data and state.key == key then
                        local lines = buildLyrics(data.syncedLyrics, "")
                        if lines then
                            --  Last.fm does not know every length: the progress bar takes it from the lyric
                            if state.duration <= 0 and tonumber(data.duration) then state.duration = tonumber(data.duration) end
                            state.lyrics = lines
                            state.lyricsState = "ready"
                            return
                        end
                    end
                end
                if state.key == key then state.lyricsState = "missing" end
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
            local source, coverUrl = state.source, state.coverUrl
            task.spawn(function()
                local lastSize
                --  the program updates the picture a moment after the title (asked twice); Last.fm / Spotify give its address
                for _, delay in (source == "nowplaying") and { 1, 3 } or { 0.2 } do
                    task.wait(delay)
                    if not alive or state.key ~= key then return end
                    local s = settings()
                    if not (s and s.Cover ~= false) then return end
                    local body
                    if source == "nowplaying" then body = httpGet(HOST .. "/api/cover", true)
                    elseif coverUrl then body = httpGet(coverUrl, true) end
                    if body and #body > 100 and #body ~= lastSize then
                        lastSize = #body
                        applyCover(key, body)
                        --  the colour of the cover (the program picks the most common colour of the picture)
                        if source == "nowplaying" then
                            local c = getJson(HOST .. "/api/cover/color")
                            if c and tonumber(c.r) and tonumber(c.g) and tonumber(c.b) and state.key == key then
                                state.coverColor = Color3.fromRGB(math.clamp(c.r, 0, 255), math.clamp(c.g, 0, 255), math.clamp(c.b, 0, 255))
                            end
                        end
                    end
                end
            end)
        end

        --  poll thread: Now Playing: /api/query once a second, /api/query/progress about 3 times a second;
        --  Spotify every 3 s, Last.fm every 5 s (the position runs forward on the clock in between) --------------------------
        task.spawn(function()
            local tick, fails, lastSource = 0, 0, nil
            while alive do
                local s = settings()
                if s and s.Enabled then
                    local src = sourceName()
                    if src ~= lastSource then
                        lastSource = src
                        state.source = src
                        state.key, state.hasSong, state.lyrics, state.lyricsState = "", false, nil, "none"
                        tick, fails = 0, 0
                    end
                    if src ~= "nowplaying" or tick % 3 == 0 then
                        local info, err = pollers[src]()
                        if info then
                            fails = 0
                            state.online = true
                            state.hasSong = info.hasSong == true
                            if state.hasSong then
                                state.paused = info.paused == true
                                state.album = info.album
                                state.duration = info.duration
                                state.coverUrl = info.coverUrl
                                local key = info.title .. "|" .. info.artist
                                if key ~= state.key then
                                    state.title, state.artist, state.key = info.title, info.artist, key
                                    state.posMs, state.posAt = info.posMs or 0, os.clock()
                                    fetchLyrics(key, info.title, info.artist, info.duration)
                                    fetchCover(key)
                                elseif info.posMs then
                                    state.posMs, state.posAt = info.posMs, os.clock()
                                end
                                state.status = state.paused and "Paused" or "Playing"
                            else
                                state.status = "No song is playing"
                                state.key = ""
                                state.lyrics = nil
                                state.lyricsState = "none"
                            end
                        else
                            fails += 1
                            local text
                            if src == "nowplaying" then
                                if HOST == DEFAULT_HOST and touchOnly then
                                    text = "No music source: set getgenv().KiciaLastfmUser + KiciaLastfmKey"
                                else
                                    text = "Now Playing service not found at " .. HOST .. (err and (" (" .. tostring(err) .. ")") or "")
                                end
                            else
                                text = tostring(err)
                            end
                            state.status = text
                            --  a web source can miss a poll now and then: the song stays for two misses
                            if src == "nowplaying" or fails >= 3 then
                                state.online = false
                                state.hasSong = false
                            end
                        end
                    end
                    if src == "nowplaying" and state.online and state.hasSong then
                        local p = getJson(HOST .. "/api/query/progress")
                        if p and tonumber(p.progress) then
                            state.posMs = tonumber(p.progress)
                            state.posAt = os.clock()
                        end
                    end
                    tick += 1
                    if src == "nowplaying" then task.wait(state.online and 0.33 or 2) else task.wait(POLL_SECONDS[src] or 3) end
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
        local active = 1
        local shownIndex, shownLyrics = nil, nil

        local function clearGlyphs(slot)
            for _, g in slot.glyphs do g.label:Destroy() end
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
            for r, row in rows do
                local rowW = 0
                for _, item in row do rowW += item.w end
                local x = (CANVAS_W - rowW) / 2
                local y = top + (r - 1) * rowH
                for _, item in row do
                    if item.ch ~= " " then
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
                                or (count <= 1 and 0 or (index / (count - 1)) * reveal),
                            --  a line without word times: with Word Pop on, the glyphs appear as the line is sung
                            sungAppear = (index / count) * slot.span,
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
        --  Last.fm cannot be controlled; Spotify needs Premium for these calls
        local function canControl()
            return state.source ~= "lastfm"
        end
        local function control(cmd)
            if type(httpRequest) ~= "function" or not canControl() then return end
            local source, wasPaused = state.source, state.paused
            if cmd == "toggle" then
                state.posMs, state.posAt = positionMs(0), os.clock()
                state.paused = not state.paused
            end
            task.spawn(function()
                if source == "spotify" then
                    local token = genv("KiciaSpotifyToken")
                    if not token then return end
                    local method, path = "POST", nil
                    if cmd == "toggle" then method, path = "PUT", wasPaused and "play" or "pause"
                    elseif cmd == "next" then path = "next"
                    elseif cmd == "prev" then path = "previous" end
                    if path then
                        pcall(httpRequest, { Url = "https://api.spotify.com/v1/me/player/" .. path, Method = method, Headers = { Authorization = "Bearer " .. token }, Body = "" })
                    end
                else
                    pcall(httpRequest, { Url = HOST .. "/api/control?cmd=" .. cmd, Method = "GET", Headers = { ["X-NowPlaying"] = "1" } })
                end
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

        --  Material 3 wavy progress indicator (https://m3.material.io/components/progress-indicators): the played part is a wave
        --  that runs forward while the song plays and flattens when it is paused, then a gap, the straight remaining track and
        --  the stop dot at its end. Made of short rounded segments laid along a sine curve.
        local function makeWave(parent, width)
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
        --  a tap (or a click) on the island opens it for a while, or closes it when it is open; the buttons are left alone.
        --  This is how it opens on a phone, where there is no mouse to hover with.
        islandFrame.InputBegan:Connect(function(input)
            local kind = input.UserInputType
            if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then return end
            local x, y = input.Position.X, input.Position.Y
            for _, b in iButtons do
                local bp, bs = b.AbsolutePosition, b.AbsoluteSize
                if b.Active and x >= bp.X and x <= bp.X + bs.X and y >= bp.Y and y <= bp.Y + bs.Y then return end
            end
            expandUntil = (islandOpen > 0.5) and 0 or (os.clock() + 8)
        end)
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
            local hover = false
            if UserInputService.MouseEnabled then
                local m = UserInputService:GetMouseLocation()
                local p, z = islandFrame.AbsolutePosition, islandFrame.AbsoluteSize
                hover = m.X >= p.X and m.X <= p.X + z.X and m.Y >= p.Y and m.Y <= p.Y + z.Y
            end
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
            local controls = canControl()
            for _, b in iButtons do
                b.TextTransparency = controls and (1 - open) or 1
                b.Active = controls and open > 0.8
                b.TextColor3 = b == iPlay and accent or WHITE
            end
            for _, bar in iPauseBars do
                bar.Visible = controls and not state.paused and open > 0.02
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

        local WIGGLE_FPS = 8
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
            if showHud and m3Wave then
                cardWave.update(barFill.Size.X.Scale, accent, LINE, 0, state.hasSong and not state.paused, dt)
            else
                cardWave.hide()
            end

            --  3D lyrics
            local camera = workspace.CurrentCamera
            local show3d = on and s.Lyrics3D ~= false and state.hasSong and state.lyrics ~= nil and camera ~= nil
            if not show3d then
                for _, sl in slots do put(sl.sgui, "Enabled", false) end
                shownIndex, shownLyrics = nil, nil
                if bloom ~= nil then pcall(function() bloom:Destroy() end); bloom = nil end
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
            local lyricOp = math.clamp((s.Opacity or 100) / 100, 0.1, 1)
            local rainbowPhase = (os.clock() * 0.15) % 1
            local wiggle = s.Wiggle ~= false
            local glow = s.Glow ~= false
            --  Neon: a text cannot have a material, but a SurfaceGui can be emissive: Brightness above 1 makes the glyphs
            --  shine like a Neon part (Roblox adds the bloom around them when Bloom / Future lighting is on)
            local neon = s.NeonGlow == true -- off unless switched on; does not need the plain Glow
            local wordPop = s.WordPop ~= false
            local showTr = s.Translation ~= false
            local follow = s.Follow ~= false
            local rainbow = s.Rainbow == true
            if neon and s.LyricsBloom ~= false then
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
            local frame = math.floor(os.clock() * WIGGLE_FPS)
            local fadeStep = math.min(1, dt / 0.4)
            local followStep = 1 - math.exp(-dt / 0.09)
            local cf = camera.CFrame
            local camPos = cf.Position
            local ink = Color3.new(1, 1, 1)
            local sungInk = accent:Lerp(ink, 0.25)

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
                put(sl.sgui, "Brightness", neon and math.clamp(s.NeonLevel or 1.2, 1, 12) or 1)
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
                    local wallNormal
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
                    else
                        --  Neon Glow, a floating line: it is drawn right in front of the camera (closer than the weapon and
                        --  any wall) and scaled down by the same factor, so it looks exactly the same size and place on
                        --  screen but nothing can cover it, and it stays part of the scene, so the bloom reaches it
                        local toLine = sl.pos - camPos
                        local dist = toLine.Magnitude
                        local k = (neon and dist > NEAR_DIST * 1.5) and NEAR_DIST / dist or 1
                        sl.part.Size = Vector3.new(PART_W * sizeMul * k, PART_H * sizeMul * k, 0.05 * k)
                        sl.part.CFrame = CFrame.lookAt(camPos + toLine * k, camPos)
                    end
                    if sl.part.Parent ~= camera then sl.part.Parent = camera end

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
            end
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

