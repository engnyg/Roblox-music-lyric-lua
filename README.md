# Roblox-music-lyric-lua

Spotify 正在播放 + 3D 歌詞，做成 kh.lua 的「Visuals > Music」頁面（仿 NeoRaven 的 music player）。

## 內容

| 檔案 | 說明 |
|---|---|
| `music_module.lua` | Music 模組本身，給**已經整合過這個模組的 kh.lua**：直接取代 kh.lua 裡舊的 Music 區塊（從 `--  Music Lyrics:` 開頭的註解框，到 `pcall(K.StartMusic)` 那段 `task.defer`）。後來新增、舊 kh.lua 沒有預設值的設定項，模組自己會補上 |
| `friendswine_module.lua` | Friendswine 娃娃效果（移植自 NeoRaven 的 friendswine / JellyAnimation），獨立的 Visuals 頁面，同樣插在 `K.Mark("before main (j1)")` 之前 |
| `config_defaults.lua` | 第一次整合時用的 `tbl19.MusicLyrics`、`tbl19.Friendswine` 預設值（已整合 Music 的 kh.lua 不用貼 MusicLyrics；Friendswine 要整合才需要） |
| `NowPlaying/` | C# 小程式原始碼：讀取 Windows 媒體工作階段 (SMTC)，在 `127.0.0.1:9863` 提供介面，取代 Now Playing |

## 使用

1. 取得 NowPlaying.exe：可直接從 [Releases](https://github.com/engnyg/Roblox-music-lyric-lua/releases) 下載（需要 .NET 10 Runtime），或自己編譯（需要 .NET SDK 10）：

   ```
   cd NowPlaying
   dotnet publish -c Release -r win-x64 --self-contained false -p:PublishSingleFile=true -o ..\publish
   ```

2. 執行 `publish\NowPlaying.exe`（參數：`--port 9863`、`--prefer Spotify`、`--no-lyrics`、`--hide`）。
3. 已整合過 Music 的 kh.lua：用 `music_module.lua` 整段取代舊的 Music 區塊即可，預設值與分頁註冊都已經在 kh.lua 裡。第一次整合：把 `config_defaults.lua` 的預設值貼進 hub 的預設設定表，把模組插在 `K.Mark("before main (j1)")` 之前，並在 Visuals 的分頁註冊處呼叫 `K.BuildMusicPage(...)`。要 Friendswine 的話同樣處理 `friendswine_module.lua`，並呼叫 `K.BuildFriendswinePage(...)`。
4. 之後在遊戲內到 Visuals > Music 開啟 Music Lyrics。

## NowPlaying 介面

- `/api/query`、`/api/query/progress`：歌名、歌手、進度
- `/api/lyric`：歌詞 (lrclib.net，含逐字時間)。Lua 端不只用它，見下面「歌詞來源」
- `/api/cover`、`/api/cover/color`：封面圖與主色
- `/api/control?cmd=prev|toggle|next`：控制按鈕（需要標頭 `X-NowPlaying: 1`）

## 功能

播放器卡片 / 音樂島、封面、封面取色、3D 歌詞（散布角度、發光、手繪抖動、逐字彈出、彩虹、翻譯、跟隨視角、距離與偏移）、逐字歌詞。

3D 歌詞另有：貼在牆上（每句出現時定位一次，距離越遠越小）、霓虹發光與強度、歌詞專用泛光（強度、門檻）。

## 歌詞來源（同時查多個，取最佳）

換歌時 Lua 端同時向四路查歌詞，每份候選照歌名（50）、歌手（30）、時長（20）打分，有翻譯 +3、有逐字 +3，歌詞比歌長 10 秒以上 -15，採用最高分；之後才到的更好結果會換上。歌名太不像（相似度 < 0.45）或總分 < 55 的候選直接丟掉。

- NowPlaying 程式（`/api/lyric`）：它自己挑的那份，沒有附歌名時給 +6 的優先權
- LRCLIB：精確查詢 `/api/get` 與搜尋 `/api/search`
- 網易雲音樂：搜尋後取最像的兩首，連翻譯一起抓
- QQ 音樂：搜尋框建議清單後取最像的兩首，連翻譯一起抓

選單的 Online Lyric Sources 關掉就只用 NowPlaying 程式。

## 其他

- 播放器卡片有上一首 / 播放暫停 / 下一首按鈕（要有滑鼠：開著選單或滑鼠沒鎖住時）
- 歌詞地板反射（Floor Reflection）：歌詞在地板上的倒影，離地越高越淡
- 敵人身上的歌詞（Over Enemies）、歌詞貼牆、霓虹與專用泛光
- Friendswine：玩家 / 假人 / NPC（可選自己）依節拍壓扁、變寬、旋轉；Doll Music 開啟時，缺 `jelly_music.mp3` 會自動從 NeoRaven 下載到 workspace
