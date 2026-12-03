# MeloX QQ Release Notes / MeloX QQ 更新日志

## iOS

### 简体中文

- 首个公开版本：QQ 音乐协议层完整移植（扫码登录、歌单、搜索、推荐、播放、QRC 逐字歌词）
- 增加了三通道扫码登录：QQ / 微信 / QQ 音乐 App，凭证仅保存在本机
- 增加了歌单浏览、创建、收藏与曲目增删（含“我喜欢”与 QQ 微云云盘）
- 增加了多音质播放：标准 / 高品 320k / 无损 FLAC / Hi-Res，按账号权益自动降档
- 增加了 QRC 逐字歌词与翻译，自动过滤 QQ 的 `//` 空翻译占位符
- 修复了封面取色与歌单曲目缩略图（封面 pmid 资源键与适配器映射）
- 修复了歌单详情标题的 HTML 实体编码显示（如 `&#127947;` 变为 🏋️）
- 继承 MeloX 的 AutoMix 自动混音（BeatNet）、10 段 EQ、文字 PV 歌词、天际歌词与流光背景
- 裁剪了网易云专属功能：私信、播客、一起听与 Watch 端

### English

- First public release: full QQ Music protocol port (QR login, playlists, search, recommendations, playback, QRC word-timed lyrics)
- Three-channel QR login (QQ / WeChat / QQ Music app); credentials stay on-device only
- Playlist browsing, creation, subscription and track editing, plus cloud drive (Weiyun) playback
- Multi-tier playback quality (standard / 320k / lossless FLAC / Hi-Res) with entitlement-based fallback
- QRC word-by-word lyrics with translations; QQ's `//` empty placeholders are filtered out
- Fixed artwork color extraction and playlist track thumbnails (pmid resource key and adapter mapping)
- Fixed HTML-entity-encoded playlist titles (e.g. `&#127947;` rendering as 🏋️)
- Inherited from MeloX: AutoMix (BeatNet), 10-band EQ, Text PV lyrics, Skyline lyrics and flowing color background
- NetEase-only features pruned: private messages, podcasts, Listen Together and the Watch app

## macOS

### 简体中文

- 首个公开版本：macOS 桌面端与 iOS 共享同一 QQ 音乐协议层与播放引擎
- 三通道扫码登录（QQ / 微信 / QQ 音乐 App），凭证仅保存在本机
- 歌单浏览、创建、收藏与曲目增删（含“我喜欢”与 QQ 微云云盘）
- 多音质播放：标准 / 高品 320k / 无损 FLAC / Hi-Res，按账号权益自动降档
- AutoMix 自动混音（BeatNet Core ML）、10 段 EQ、文字 PV 歌词、天际歌词与流光背景
- 修复了封面取色与歌单标题的 HTML 实体编码显示（如 `&#127947;` 变为 🏋️）
- 裁剪了网易云专属功能：私信、播客、一起听与 Watch 端

### English

- First public release: the macOS app shares the QQ Music protocol layer and playback engine with iOS
- Three-channel QR login with on-device credentials
- Playlist management plus cloud drive (Weiyun) browsing and playback
- Multi-tier playback quality with entitlement-based fallback
- AutoMix (BeatNet Core ML), 10-band EQ, Text PV lyrics, Skyline lyrics and flowing color background
- Fixed artwork color extraction and HTML-entity-encoded playlist titles
- NetEase-only features pruned: private messages, podcasts, Listen Together and the Watch app
