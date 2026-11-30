// NowPlaying - 取代 Now Playing 的小程式 (C#)
// 讀取 Windows 媒體工作階段 (SMTC, 例如 Spotify)，在 127.0.0.1:9863 提供與 Now Playing 相同的介面，給 kh.lua 的 Music Lyrics 使用:
//   GET /api/query           -> { player = { hasSong, isPaused, seekbarCurrentPosition }, track = { title, author, album, duration, durationHuman } }
//   GET /api/query/progress  -> { progress = 毫秒 }
//   GET /api/lyric           -> { hasLyric, lrc, hasTranslatedLyric, translatedLyric }   (歌詞來自 lrclib.net)
//   GET /api/cover           -> 目前歌曲的封面圖 (image/jpeg 或 image/png)，沒有封面時 404
//   GET /api/cover/color     -> { r, g, b }  封面的主色 (最多像素的 5-bit 色塊平均，同 NeoRaven 的 ArtworkColors)
//   GET /api/control?cmd=toggle|play|pause|next|prev|seek&ms=123   (需要標頭 X-NowPlaying) -> { ok }
//   /api/lyric 在 lrclib 有逐字歌詞時另外附 lines = [ { t, e, text, words = [ { t, text } ] } ]
// 參數: --port 9863   --prefer Spotify   --no-lyrics   --hide (隱藏主控台視窗)
//       --lan  讓同一個 Wi-Fi 的手機 (iOS / Android 的 executor) 連得到: 監聽所有網卡 (需要以系統管理員身分執行，並放行防火牆埠)

using System.Collections.Concurrent;
using System.Net;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.WindowsRuntime;
using System.Text;
using System.Text.Encodings.Web;
using System.Text.Json;
using Windows.Media.Control;

internal static class Program
{
    [DllImport("kernel32.dll")] private static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] private static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    private static readonly JsonSerializerOptions Json = new() { Encoder = JavaScriptEncoder.UnsafeRelaxedJsonEscaping };
    private static readonly HttpClient Http = new() { Timeout = TimeSpan.FromSeconds(6) };
    private static readonly ConcurrentDictionary<string, object> LyricCache = new();

    private static int _port = 9863;
    private static string _prefer = "Spotify";
    private static bool _noLyrics;
    private static bool _lan;
    private static GlobalSystemMediaTransportControlsSessionManager _manager = null!;

    private sealed record Np(bool HasSong, bool Paused, string Title, string Artist, string Album, double DurationSec, long PositionMs);

    private static async Task<int> Main(string[] args)
    {
        Console.OutputEncoding = Encoding.UTF8;
        bool hide = false;
        for (int i = 0; i < args.Length; i++)
        {
            switch (args[i].ToLowerInvariant())
            {
                case "--port" when i + 1 < args.Length && int.TryParse(args[i + 1], out var p): _port = p; i++; break;
                case "--prefer" when i + 1 < args.Length: _prefer = args[++i]; break;
                case "--no-lyrics": _noLyrics = true; break;
                case "--lan": _lan = true; break;
                case "--hide": hide = true; break;
            }
        }
        Http.DefaultRequestHeaders.UserAgent.ParseAdd("NowPlaying-cs/1.0");

        _manager = await GlobalSystemMediaTransportControlsSessionManager.RequestAsync();

        var listener = new HttpListener();
        listener.Prefixes.Add(_lan ? $"http://+:{_port}/" : $"http://127.0.0.1:{_port}/");
        try
        {
            listener.Start();
        }
        catch (Exception e)
        {
            Console.WriteLine($"無法在 {(_lan ? "0.0.0.0" : "127.0.0.1")}:{_port} 啟動 (埠被占用? 可能原本的 Now Playing 還在執行；--lan 需要系統管理員身分): {e.Message}");
            return 1;
        }
        Console.WriteLine($"Now Playing (SMTC) 已啟動: http://127.0.0.1:{_port}/api/query    按 Ctrl+C 結束");
        if (hide) ShowWindow(GetConsoleWindow(), 0);

        string lastTitle = "";
        while (listener.IsListening)
        {
            HttpListenerContext context;
            try { context = await listener.GetContextAsync(); }
            catch { break; }
            _ = Task.Run(async () =>
            {
                try
                {
                    await HandleAsync(context, t =>
                    {
                        if (t != lastTitle) { lastTitle = t; Console.WriteLine("[song] " + t); }
                    });
                }
                catch (Exception e)
                {
                    Console.WriteLine("[error] " + e.Message);
                    try { context.Response.Abort(); } catch { }
                }
            });
        }
        return 0;
    }

    private static GlobalSystemMediaTransportControlsSession? PickSession()
    {
        var sessions = _manager.GetSessions();
        if (_prefer.Length > 0)
        {
            foreach (var s in sessions)
                if (s.SourceAppUserModelId.Contains(_prefer, StringComparison.OrdinalIgnoreCase)) return s;
        }
        return _manager.GetCurrentSession() ?? (sessions.Count > 0 ? sessions[0] : null);
    }

    private static async Task<Np> ReadAsync()
    {
        var empty = new Np(false, true, "", "", "", 0, 0);
        var session = PickSession();
        if (session == null) return empty;
        try
        {
            var props = await session.TryGetMediaPropertiesAsync();
            if (props == null || string.IsNullOrEmpty(props.Title)) return empty;
            var playing = session.GetPlaybackInfo().PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing;
            var timeline = session.GetTimelineProperties();
            double duration = Math.Max(0, (timeline.EndTime - timeline.StartTime).TotalSeconds);
            var position = timeline.Position;
            if (playing)
            {
                var elapsed = DateTimeOffset.UtcNow - timeline.LastUpdatedTime;
                if (elapsed.TotalSeconds > 0 && elapsed.TotalSeconds < 3600) position += elapsed;
            }
            double ms = Math.Max(0, position.TotalMilliseconds);
            if (duration > 0) ms = Math.Min(ms, duration * 1000);
            return new Np(true, !playing, props.Title, props.Artist ?? "", props.AlbumTitle ?? "", duration, (long)Math.Round(ms));
        }
        catch (Exception e)
        {
            Console.WriteLine("[warn] " + e.Message);
            return empty;
        }
    }

    private static async Task<(byte[]? Bytes, string Type)> ReadCoverAsync()
    {
        var session = PickSession();
        if (session == null) return (null, "image/jpeg");
        try
        {
            var props = await session.TryGetMediaPropertiesAsync();
            if (props?.Thumbnail == null) return (null, "image/jpeg");
            using var stream = await props.Thumbnail.OpenReadAsync();
            using var net = stream.AsStreamForRead();
            using var memory = new MemoryStream();
            await net.CopyToAsync(memory);
            if (memory.Length == 0) return (null, "image/jpeg");
            return (memory.ToArray(), string.IsNullOrEmpty(stream.ContentType) ? "image/jpeg" : stream.ContentType);
        }
        catch (Exception e)
        {
            Console.WriteLine("[cover] " + e.Message);
            return (null, "image/jpeg");
        }
    }

    private static async Task<object> LyricAsync(Np np)
    {
        object none = new { hasLyric = false, lrc = "", hasTranslatedLyric = false, translatedLyric = "" };
        if (_noLyrics || !np.HasSong) return none;
        var key = np.Title + "|" + np.Artist;
        if (LyricCache.TryGetValue(key, out var cached)) return cached;
        object value = none;
        try
        {
            var url = "https://lrclib.net/api/get?artist_name=" + Uri.EscapeDataString(np.Artist)
                + "&track_name=" + Uri.EscapeDataString(np.Title)
                + (np.DurationSec > 0 ? "&duration=" + (int)Math.Round(np.DurationSec) : "");
            using var response = await Http.GetAsync(url);
            if (response.IsSuccessStatusCode)
            {
                using var doc = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
                var root = doc.RootElement;
                string synced = root.TryGetProperty("syncedLyrics", out var s1) && s1.ValueKind == JsonValueKind.String ? s1.GetString() ?? "" : "";
                // lrclib also keeps a word-timed version (YAML "lyricsfile"): lines with a start time and the start of every word
                List<LyricLine>? lines = null;
                if (root.TryGetProperty("lyricsfile", out var lf) && lf.ValueKind == JsonValueKind.String && !string.IsNullOrEmpty(lf.GetString()))
                {
                    try { lines = ParseLyricsFile(lf.GetString()!); } catch (Exception e) { Console.WriteLine("[lyric] lyricsfile: " + e.Message); }
                    if (lines != null && lines.Count == 0) lines = null;
                }
                if (lines != null)
                {
                    var lrc = new StringBuilder();
                    foreach (var l in lines)
                        lrc.Append($"[{l.T / 60000:00}:{l.T / 1000 % 60:00}.{l.T % 1000 / 10:00}]{l.Text}\n");
                    value = new
                    {
                        hasLyric = true,
                        lrc = lrc.ToString(),
                        hasTranslatedLyric = false,
                        translatedLyric = "",
                        hasWordLyric = lines.Any(l => l.Words.Count > 0),
                        lines = lines.Select(l => new { t = l.T, e = l.E, text = l.Text, words = l.Words.Select(w => new { t = w.T, text = w.Text }) }),
                    };
                }
                else if (synced.Length > 0)
                    value = new { hasLyric = true, lrc = synced, hasTranslatedLyric = false, translatedLyric = "" };
            }
        }
        catch (Exception e)
        {
            Console.WriteLine($"[lyric] {key} : {e.Message}");
        }
        if (LyricCache.Count > 50) LyricCache.Clear();
        LyricCache[key] = value;
        return value;
    }

    // ---- lrclib "lyricsfile" (YAML): lines[] { text, start_ms, end_ms, words[] { text, start_ms } } -----------------------
    private sealed class LyricWord { public long T; public string Text = ""; }
    private sealed class LyricLine { public long T; public long E; public string Text = ""; public List<LyricWord> Words = new(); }

    private static string Scalar(string v)
    {
        v = v.Trim();
        if (v.Length >= 2 && v[0] == '\'' && v[^1] == '\'') return v[1..^1].Replace("''", "'");
        if (v.Length >= 2 && v[0] == '"' && v[^1] == '"')
        {
            try { return JsonSerializer.Deserialize<string>(v) ?? ""; } catch { return v[1..^1]; }
        }
        return v;
    }

    private static long Number(string v) => long.TryParse(v.Trim(), out var n) ? n : 0;

    private static List<LyricLine> ParseLyricsFile(string yaml)
    {
        var lines = new List<LyricLine>();
        LyricLine? cur = null;
        bool inLines = false, inWords = false;
        foreach (var raw in yaml.Replace("\r", "").Split('\n'))
        {
            if (!inLines)
            {
                if (raw.TrimEnd() == "lines:") inLines = true;
                continue;
            }
            if (raw.Length == 0) continue;
            if (raw[0] != ' ' && !raw.StartsWith("- ")) break; // the next top-level key
            if (raw.StartsWith("- text:"))
            {
                cur = new LyricLine { Text = Scalar(raw[7..]) };
                lines.Add(cur);
                inWords = false;
            }
            else if (cur == null) continue;
            else if (raw.StartsWith("  start_ms:") && !inWords) cur.T = Number(raw[11..]);
            else if (raw.StartsWith("  end_ms:")) cur.E = Number(raw[9..]);
            else if (raw.TrimEnd() == "  words:") inWords = true;
            else if (raw.StartsWith("  - text:")) { inWords = true; cur.Words.Add(new LyricWord { Text = Scalar(raw[9..]) }); }
            else if (raw.StartsWith("    start_ms:") && cur.Words.Count > 0) cur.Words[^1].T = Number(raw[13..]);
        }
        return lines;
    }

    // ---- cover colour: the most populated 5-bit RGB cluster, averaged (NeoRaven's ArtworkColors) ------------------------
    private static async Task<(int R, int G, int B)?> CoverColorAsync(byte[] picture)
    {
        try
        {
            using var memory = new Windows.Storage.Streams.InMemoryRandomAccessStream();
            await memory.WriteAsync(picture.AsBuffer());
            memory.Seek(0);
            var decoder = await Windows.Graphics.Imaging.BitmapDecoder.CreateAsync(memory);
            var transform = new Windows.Graphics.Imaging.BitmapTransform { ScaledWidth = 64, ScaledHeight = 64 };
            var data = await decoder.GetPixelDataAsync(
                Windows.Graphics.Imaging.BitmapPixelFormat.Bgra8, Windows.Graphics.Imaging.BitmapAlphaMode.Straight,
                transform, Windows.Graphics.Imaging.ExifOrientationMode.IgnoreExifOrientation,
                Windows.Graphics.Imaging.ColorManagementMode.DoNotColorManage);
            var px = data.DetachPixelData();
            var counts = new int[32768];
            var red = new long[32768]; var green = new long[32768]; var blue = new long[32768];
            for (int i = 0; i + 3 < px.Length; i += 4)
            {
                int b = px[i], g = px[i + 1], r = px[i + 2], a = px[i + 3];
                if (a < 128) continue;
                int bin = (r >> 3) << 10 | (g >> 3) << 5 | (b >> 3);
                counts[bin]++; red[bin] += r; green[bin] += g; blue[bin] += b;
            }
            // Pictures often have a white / black / grey border or background (a red cover on a white square), which would
            // win by pixel count. Colourful clusters are chosen first; only if the whole picture is grey is a grey one used.
            int winner = -1, greyWinner = -1;
            for (int bin = 0; bin < counts.Length; bin++)
            {
                if (counts[bin] == 0) continue;
                int r = (int)(red[bin] / counts[bin]), g = (int)(green[bin] / counts[bin]), b = (int)(blue[bin] / counts[bin]);
                int max = Math.Max(r, Math.Max(g, b)), min = Math.Min(r, Math.Min(g, b));
                double sat = max == 0 ? 0 : (max - min) / (double)max;
                bool colourful = sat >= 0.25 && max >= 40;
                if (colourful) { if (winner < 0 || counts[bin] > counts[winner]) winner = bin; }
                else if (greyWinner < 0 || counts[bin] > counts[greyWinner]) greyWinner = bin;
            }
            if (winner < 0) winner = greyWinner;
            if (winner < 0) return null;
            return ((int)(red[winner] / counts[winner]), (int)(green[winner] / counts[winner]), (int)(blue[winner] / counts[winner]));
        }
        catch (Exception e)
        {
            Console.WriteLine("[color] " + e.Message);
            return null;
        }
    }

    // ---- transport buttons ----------------------------------------------------------------------------------------------
    private static async Task<bool> ControlAsync(string cmd, long seekMs)
    {
        var session = PickSession();
        if (session == null) return false;
        try
        {
            return cmd switch
            {
                "toggle" => await session.TryTogglePlayPauseAsync(),
                "play" => await session.TryPlayAsync(),
                "pause" => await session.TryPauseAsync(),
                "next" => await session.TrySkipNextAsync(),
                "prev" => await session.TrySkipPreviousAsync(),
                "seek" => await session.TryChangePlaybackPositionAsync(seekMs * 10000),
                _ => false,
            };
        }
        catch (Exception e)
        {
            Console.WriteLine("[control] " + e.Message);
            return false;
        }
    }

    private static string Clock(double seconds)
    {
        int s = (int)Math.Max(0, Math.Floor(seconds));
        return $"{s / 60}:{s % 60:00}";
    }

    private static async Task SendAsync(HttpListenerContext context, byte[] bytes, string type, int status = 200)
    {
        var response = context.Response;
        response.StatusCode = status;
        response.ContentType = type;
        response.ContentLength64 = bytes.Length;
        await response.OutputStream.WriteAsync(bytes);
        response.OutputStream.Close();
    }

    private static Task SendJsonAsync(HttpListenerContext context, object value, int status = 200) =>
        SendAsync(context, JsonSerializer.SerializeToUtf8Bytes(value, Json), "application/json; charset=utf-8", status);

    private static async Task HandleAsync(HttpListenerContext context, Action<string> onSong)
    {
        var path = context.Request.Url!.AbsolutePath.TrimEnd('/');
        if (path.StartsWith("/api")) path = path[4..];

        switch (path)
        {
            case "/cover":
            {
                var (bytes, type) = await ReadCoverAsync();
                if (bytes != null) await SendAsync(context, bytes, type);
                else await SendJsonAsync(context, new { error = "no cover" }, 404);
                return;
            }
            case "/cover/color":
            {
                var (bytes, _) = await ReadCoverAsync();
                var color = bytes != null ? await CoverColorAsync(bytes) : null;
                if (color is { } c) await SendJsonAsync(context, new { r = c.R, g = c.G, b = c.B });
                else await SendJsonAsync(context, new { error = "no cover" }, 404);
                return;
            }
            case "/control":
            {
                // a web page can also reach 127.0.0.1, so a custom header (which a page cannot add without a preflight) is required
                if (context.Request.Headers["X-NowPlaying"] == null)
                {
                    await SendJsonAsync(context, new { ok = false, error = "header X-NowPlaying required" }, 403);
                    return;
                }
                var cmd = (context.Request.QueryString["cmd"] ?? "").ToLowerInvariant();
                long.TryParse(context.Request.QueryString["ms"], out var seek);
                await SendJsonAsync(context, new { ok = await ControlAsync(cmd, seek) });
                return;
            }
            case "/query":
            case "/query/progress":
            case "/lyric":
            case "/query/hasSong":
            case "/query/isConnected":
                break;
            default:
                await SendJsonAsync(context, new { error = "not found" }, 404);
                return;
        }

        var np = await ReadAsync();
        if (np.HasSong) onSong(np.Artist + " - " + np.Title);

        switch (path)
        {
            case "/query":
                await SendJsonAsync(context, new
                {
                    player = new
                    {
                        hasSong = np.HasSong,
                        isPaused = np.Paused,
                        seekbarCurrentPosition = (int)Math.Floor(np.PositionMs / 1000.0),
                        seekbarCurrentPositionHuman = Clock(np.PositionMs / 1000.0),
                    },
                    track = new
                    {
                        title = np.Title,
                        author = np.Artist,
                        album = np.Album,
                        duration = (int)Math.Round(np.DurationSec),
                        durationHuman = Clock(np.DurationSec),
                    },
                });
                break;
            case "/query/progress":
                await SendJsonAsync(context, new { progress = np.PositionMs });
                break;
            case "/lyric":
            {
                // /api/lyric?title=..&artist=..&duration=sec asks for another song (handy for testing)
                var qTitle = context.Request.QueryString["title"];
                if (!string.IsNullOrEmpty(qTitle))
                {
                    double.TryParse(context.Request.QueryString["duration"], out var qDur);
                    np = new Np(true, true, qTitle, context.Request.QueryString["artist"] ?? "", "", qDur, 0);
                }
                await SendJsonAsync(context, await LyricAsync(np));
                break;
            }
            case "/query/hasSong":
                await SendJsonAsync(context, new { data = np.HasSong });
                break;
            default:
                await SendJsonAsync(context, new { data = true });
                break;
        }
    }
}
