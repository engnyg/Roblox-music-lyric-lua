# Roblox-music-lyric-lua

Spotify 正在播放 + 3D 歌詞，做成 kh.lua 的「Visuals > Music」頁面（仿 NeoRaven 的 music player）。

## 內容

| 檔案 | 說明 |
|---|---|
| `music_module.lua` | Music 模組本身（插在 `K.Mark("before main (j1)")` 之前，並需要 `tbl19.MusicLyrics` 預設值與選單頁） |
| `NowPlaying/` | C# 小程式原始碼：讀取 Windows 媒體工作階段 (SMTC)，在 `127.0.0.1:9863` 提供介面，取代 Now Playing |

## 使用

1. 取得 NowPlaying.exe：可直接從 [Releases](https://github.com/engnyg/Roblox-music-lyric-lua/releases) 下載（需要 .NET 10 Runtime），或自己編譯（需要 .NET SDK 10）：

   ```
   cd NowPlaying
   dotnet publish -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o ..\publish
   ```

2. 執行 `publish\NowPlaying.exe`（參數：`--port 9863`、`--prefer Spotify`、`--no-lyrics`、`--hide`）。
3. 把 `music_module.lua` 放進 kh.lua，之後在遊戲內到 Visuals > Music 開啟 Music Lyrics。

## NowPlaying 介面

- `/api/query`、`/api/query/progress`：歌名、歌手、進度
- `/api/lyric`：歌詞 (lrclib.net，含逐字時間)
- `/api/cover`、`/api/cover/color`：封面圖與主色
- `/api/control?cmd=prev|toggle|next`：控制按鈕（需要標頭 `X-NowPlaying: 1`）

## 功能

播放器卡片 / 音樂島、封面、封面取色、3D 歌詞（散布角度、發光、手繪抖動、逐字彈出、彩虹、翻譯、跟隨視角、距離與偏移）、逐字歌詞。

3D 歌詞另有：貼在牆上（每句出現時定位一次，距離越遠越小）、霓虹發光與強度、歌詞專用泛光（強度、門檻）。
