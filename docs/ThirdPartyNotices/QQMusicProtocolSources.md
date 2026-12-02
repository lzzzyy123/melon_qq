# QQ 音乐协议层来源声明

MeloX 的 QQ 音乐协议层（`MeloXShared/Networking/QQMusic/`）与歌词解码
golden 测试（`Tools/QQMusicProtocolChecks/`）移植自
[Wow-CaiCai/Coda](https://github.com/Wow-CaiCai/Coda)（AGPL-3.0，与其余
MeloX 代码同许可证族，兼容）。Coda 侧对应文件的头部标注了更早的 MIT 谱系，
移植时保留并在各文件头部注明。谱系与适配说明如下。

## 移植文件对照

| MeloX 文件 | Coda 原文件 | 上游谱系 |
| --- | --- | --- |
| `MeloXShared/Networking/QQMusic/QQMusicService.swift` | `Core/API/Providers/QQMusicAPI.swift` | XIaodou0416/Beans-Music（MIT）；qq-music-api |
| `MeloXShared/Networking/QQMusic/QQMusicAuthStore.swift` | `Core/API/Providers/QQMusicAuth.swift` | XIaodou0416/Beans-Music（MIT）；逆向自 wp_MusicApi |
| `MeloXShared/Networking/QQMusic/QQMusicAdditionalLogin.swift` | `Core/API/Providers/QQMusicAdditionalLogin.swift` | yakult-green-tea/qq-music-api（MIT）等 |
| `MeloXShared/Networking/QQMusic/QQMusicCollectionTransport.swift` | `Core/API/Providers/QQMusicCollectionTransport.swift` | yakult-green-tea/qq-music-api（MIT）；jixunmoe/qmweb-sign |
| `MeloXShared/Networking/QQMusic/QQMusicPlaybackCache.swift` | `Core/API/Providers/QQMusicPlaybackCache.swift` | folia-major（qq-music-api 内嵌后端） |
| `MeloXShared/Networking/QQMusic/QQPlaybackError.swift` | `Core/API/Providers/QQPlaybackError.swift` | XIaodou0416/Beans-Music（MIT） |
| `MeloXShared/Networking/QQMusic/QQMusicModels.swift` | `ProviderModels.swift`、`SettingsManager.swift`、`AudioQualityCheck.swift`、`MusicMembership.swift`、`NeteaseAPI.swift` 的 QQ 相关片段 | XIaodou0416/Beans-Music（MIT） |
| `MeloXShared/Networking/QQMusic/QQMusicCredentialStore.swift` | `Core/Storage/MusicProvider.swift`（ProviderCredentialDefaults） | XIaodou0416/Beans-Music（MIT） |
| `MeloXShared/Networking/QQMusic/QQNoRedirectDelegate.swift` | `QQMusicAuth.swift` 尾部类 | XIaodou0416/Beans-Music（MIT） |
| `Tools/QQMusicProtocolChecks/Tests/QQMusicProtocolTests/QQAuthorizationTests.swift` 等 3 个测试 | `Tests/CodaCoreTests/QQ{Authorization,MusicFeature,MusicPlayback}Tests.swift` | 同上 |

MeloX 原有的歌词解码链（`MeloX/Core/Lyrics/` 与 `MeloXDesktop/Core/Lyrics/`
的 `QQMusicModifiedDES` / `QQMusicLyricDecoder`）早于本次移植存在，
Coda 的同名文件即源自 MeloX；本次仅为协议层测试新增了
`QRCDecodeGoldenTests.swift` golden 夹具（自生成自验证）。

## 移植改造（不改变协议行为）

- 类型重命名：`QQMusicAPI`→`QQMusicService`、`QQMusicAuth`→`QQMusicAuthStore`、
  `ProviderSong/Artist/Album/Playlist/RequestError`→`QQSong`/`QQArtist`/`QQAlbum`/
  `QQPlaylist`/`QQRequestError`、`ProviderAudioQuality`→`QQMusicQuality`、
  `AudioQuality`→`QQMusicAudioQuality`、`AudioQualityCheck`→`QQMusicQualityCheck`、
  `NeteaseAPI.SearchType`→`QQCatalogSearchType`、`MusicAccountValidity`→
  `QQMusicAccountValidity`、`MusicMembership`（QQ 子集）→`QQMusicMembership`。
- 剥离多平台聚合依赖：`ProviderSongSource`（source 参数）、Coda 的
  `AccountStore`/`MusicAccountManager` 全局 UI 状态副作用、
  `NeteaseAPIError`/`MusicProviderError` 跨模块错误借用，均替换为本模块
  内的 QQ 专属定义。
- 凭证持久化：`ProviderCredentialDefaults`→`QQMusicCredentialStore`（Keychain，
  键与服务名换 `melox.qqmusic.*` / `MeloX.qqmusic.credentials` 命名空间）。
- 隔离标注：工程构建设 `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`，协议层
  类型与顶层声明加 `nonisolated`；`QQMusicAuthStore` 用 `@Observable`
  （MeloX 习惯用法）替代 Combine `ObservableObject`。
- `QQMusicService` 保留 `shared` 单例（与原实现一致的进程级缓存语义），
  同时保留 `init(configuration:authentication:)` 注入口供测试与 Phase 3
  适配层使用。

## 许可证

- MeloX：GPL-3.0（见仓库 `LICENSE`）。
- Coda：AGPL-3.0。其 QQ 协议实现标注的上游谱系为 MIT（Beans-Music、
  qq-music-api、qmweb-sign）。本目录代码在 MeloX 内随 GPL-3.0 分发；
  上游 MIT 声明见各文件头。
- 本目录实现仅供学习交流，请遵守 QQ 音乐服务条款。
