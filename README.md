# Roblox-music-lyric-lua

Spotify 正在播放 + 3D 歌詞，做成 kh.lua 的「Visuals > Music」頁面（仿 NeoRaven 的 music player）。

## 內容

| 檔案 | 說明 |
|---|---|
| `music_module.lua` | Music 模組本身（插在 `K.Mark("before main (j1)")` 之前，並需要 `tbl19.MusicLyrics` 預設值與選單頁） |
| `NowPlaying/` | C# 小程式原始碼：讀取 Windows 媒體工作階段 (SMTC)，在 `127.0.0.1:9863` 提供介面，取代 Now Playing（只有 PC 來源需要） |

## 音樂來源（PC 與 iOS / Android 都支援）

模組會自動選來源：有 `KiciaSpotifyToken` 用 Spotify，有 `KiciaLastfmUser` + `KiciaLastfmKey` 用 Last.fm，都沒有就用 PC 的 NowPlaying.exe。想固定來源可設 `getgenv().KiciaMusicSource = "lastfm" | "spotify" | "nowplaying"`。**這些變數要在執行腳本之前設定。**

| 來源 | 平台 | 需要 | 備註 |
|---|---|---|---|
| NowPlaying.exe | PC | 在 PC 執行 `NowPlaying.exe` | 位置、暫停、封面主色、控制按鈕都有；歌詞含逐字 |
| NowPlaying.exe（區網） | iOS / Android | PC 用 `--lan`（系統管理員）執行，手機設 `getgenv().KiciaMusicHost = "http://192.168.1.5:9863"` | 手機與 PC 要在同一個 Wi-Fi，防火牆要放行 9863 |
| Last.fm | iOS / Android / PC | Spotify 開啟 Last.fm 串接（Spotify 設定 > 應用程式），並申請免費 [API key](https://www.last.fm/api/account/create) | 不需要任何程式；Last.fm 沒有播放位置和暫停狀態，歌詞從偵測到新歌開始算，用 Lyric Offset 微調；沒有控制按鈕和封面主色 |
| Spotify Web API | iOS / Android / PC | `getgenv().KiciaSpotifyToken = "<token>"`（需 `user-read-currently-playing`，1 小時有效） | 位置、暫停都準；控制按鈕需要 Premium（需再加 `user-modify-playback-state`） |

iOS 範例（放在 executor 腳本最前面）：

```lua
getgenv().KiciaLastfmUser = "你的 Last.fm 帳號"
getgenv().KiciaLastfmKey  = "你的 API key"
-- 然後貼上 kh.lua（含 music_module.lua）
```

歌詞：PC 來源先用程式的歌詞，找不到再用 lrclib.net；Last.fm 與 Spotify 直接用 lrclib.net（依歌名、歌手與長度，找不到再搜尋）。

手機操作：卡片（Card）要靠滑鼠拖曳，手機請用 **Island** 樣式，點一下島會展開，再點一下收起。封面需要 executor 支援 `writefile` 與 `getcustomasset`，沒有就只是不顯示封面。

## 使用（PC 來源）

1. 取得 NowPlaying.exe：可直接從 [Releases](https://github.com/engnyg/Roblox-music-lyric-lua/releases) 下載（需要 .NET 10 Runtime），或自己編譯（需要 .NET SDK 10）：

   ```
   cd NowPlaying
   dotnet publish -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o ..\publish
   ```

2. 執行 `publish\NowPlaying.exe`（參數：`--port 9863`、`--prefer Spotify`、`--no-lyrics`、`--hide`、`--lan`）。
3. 把 `music_module.lua` 放進 kh.lua，之後在遊戲內到 Visuals > Music 開啟 Music Lyrics。

## NowPlaying 介面

- `/api/query`、`/api/query/progress`：歌名、歌手、進度
- `/api/lyric`：歌詞 (lrclib.net，含逐字時間)
- `/api/cover`、`/api/cover/color`：封面圖與主色
- `/api/control?cmd=prev|toggle|next`：控制按鈕（需要標頭 `X-NowPlaying: 1`）

## 功能

播放器卡片 / 音樂島、封面、封面取色、3D 歌詞（散布角度、發光、手繪抖動、逐字彈出、彩虹、翻譯、跟隨視角、距離與偏移）、逐字歌詞。

3D 歌詞另有：貼在牆上（每句出現時定位一次，距離越遠越小）、霓虹發光與強度、歌詞專用泛光（強度、門檻）。
