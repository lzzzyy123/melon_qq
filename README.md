# MeloX QQ

[简体中文](README.md) | [English](README.en.md)

[![License](https://img.shields.io/github/license/lzzzyy123/melon_qq)](https://github.com/lzzzyy123/melon_qq/blob/main/LICENSE)
[![Download](https://img.shields.io/github/v/release/lzzzyy123/melon_qq)](https://github.com/lzzzyy123/melon_qq/releases)
[![stars](https://img.shields.io/github/stars/lzzzyy123/melon_qq)](https://github.com/lzzzyy123/melon_qq/stargazers)

<p align="center">
  面向 iPhone、iPad 与 Mac，使用原生 SwiftUI 构建的第三方 QQ 音乐播放器
</p>

MeloX QQ 是一个**纯客户端、无后端**的 QQ 音乐第三方应用：界面、播放引擎与歌词动效来自
[MeloX](https://github.com/youshen2/MeloX)（GPL-3.0），QQ 音乐协议层移植自
[Coda](https://github.com/Wow-CaiCai/Coda)（AGPL-3.0）——所有请求、签名、扫码登录与
QRC 歌词解码全部在设备本地完成，不经过任何中间服务器。

> MeloX QQ 是非官方开源项目，与腾讯 / QQ 音乐及其关联公司不存在隶属、合作或授权关系。
> 项目仍在开发中，接口和功能可能随 QQ 音乐服务变化而失效。

## 核心功能

### 账号与曲库

- **三通道扫码登录**：QQ / 微信 / QQ 音乐 App 扫码，凭证仅保存在本机钥匙串
- **歌单**：自建与收藏歌单的浏览、创建、收藏、增删曲目（含"我喜欢"）
- **搜索**：歌曲 / 歌手 / 专辑 / 歌单聚合搜索
- **推荐**：每日推荐歌单、排行榜、新碟上架
- **云盘**：QQ 微云匹配音频的浏览与播放
- **评论**：歌曲热评与评论分页

### 播放

- **多音质**：标准 / 高品（320k）/ 无损（FLAC）/ Hi-Res，按账号可用性自动降档
- **智能音质选择**：实测码率与音质标记优先于 BR 前缀推断
- **AutoMix 自动混音**：基于 BeatNet（Core ML）的拍点检测无缝串接
- **10 段均衡器**与空间音频
- **后台播放 / 媒体控制 / 睡眠定时**

### 歌词

- **QRC 逐字歌词**：逐字时间轴、长音检测、罗马音对齐
- **翻译行**：自动过滤 QQ 的 `//` 空翻译占位符
- **文字 PV 歌词**：[PV Tool](MeloX/Resources/PVTool-LICENSE.txt) 模板的非商业许可特效
- **天际歌词 / Apple Music / EVA 样式**多套渲染引擎
- **流光背景**：封面取色 + 动态渐变

### 已裁剪功能（诚实说明）

以下网易云专属能力在 QQ 数据源下**不可用**，入口已移除：

- 私信 / 社交动态（网易云专属）
- 播客（网易云专属内容池）
- 一起听（QQ 网页协议无对应接口）
- Apple Watch 端（上游为网易云独立客户端，未随移植）

## 安装与使用

### macOS（直接下载使用）

1. 前往 [Releases](https://github.com/lzzzyy123/melon_qq/releases) 下载 `.dmg`
   （Apple Silicon 为 `MeloX-QQ-macOS-Apple-Silicon.dmg`）；
2. 打开 `.dmg`，将 **MeloX QQ** 拖入「应用程序」文件夹——**无需开发者账号，无需续签，
   永久使用**；
3. 首次打开若被 Gatekeeper 拦截（"无法验证开发者"），任选其一：

   ```bash
   xattr -cr "/Applications/MeloX QQ.app"
   ```

   或在「系统设置 → 隐私与安全性」页面底部点击**"仍要打开"**。

> 应用未做公证（免付费开发者计划），拦截属正常现象，上述操作即可放行。

### iOS（手机端安装）

iOS 包为**未签名 `.ipa`**，需要自行完成签名安装，两种方式任选：

**方式一：SideStore / AltStore 侧载（无需电脑日常维护）**

1. 手机安装 [SideStore](https://sidestore.io) 或 [AltStore](https://altstore.io)，
   并用**免费 Apple ID** 完成配对；
2. 前往 [Releases](https://github.com/lzzzyy123/melon_qq/releases) 下载
   `MeloX-QQ-iOS-unsigned.ipa`；
3. 在 SideStore / AltStore 中选择该 `.ipa` 安装；
4. ⚠️ 免费 Apple ID 签名的应用**每 7 天过期**，需在过期前通过 Wi-Fi 刷新续签
   （付费开发者账号则为 1 年）。

**方式二：Xcode 自行编译签名（推荐长期使用）**

1. 克隆仓库并用 Xcode 打开：

   ```bash
   git clone https://github.com/lzzzyy123/melon_qq.git
   open melon_qq/MeloX.xcodeproj
   ```

2. 选择 `MeloX` Target → Signing & Capabilities → 填入**自己的 Apple ID /
   开发团队**（免费个人团队即可），必要时更换 Bundle Identifier；
3. 连接 iPhone，选择设备后 `Cmd + R` 运行安装。

### 运行环境

- iOS / iPadOS 17.0 或更高版本
- macOS 15.0 或更高版本
- 从源码构建：Xcode 16+（Swift 5 语言模式）

## 本地构建

```bash
git clone https://github.com/lzzzyy123/melon_qq.git
open melon_qq/MeloX.xcodeproj
```

- 移动端选择 `MeloX` Target，桌面端选择 `MeloX Desktop` Target；
- 桌面端构建无需签名配置（`xcodebuild` + `CODE_SIGNING_ALLOWED=NO` 即可）；
- iOS 真机需要在 Signing & Capabilities 设置个人开发团队。

无需部署后端服务，无需配置第三方 API 地址。

## 协议测试

QQ 协议层附带了独立可跑的验证 harness（77 个测试 / 10 个套件）：

```bash
bash Tools/QQMusicProtocolChecks/run.sh
```

覆盖请求签名、QR 登录态、歌单读写、播放 URL 解析、QRC 歌词解码 golden
以及模型适配映射。

## 已知限制

- 播放地址依赖 QQ 的 vkey 风控，个别歌曲 / 网络环境可能触发降档或拒绝；
- 欺诈 / 试听片段：非 VIP 账号对 VIP 曲目只有试听；
- 上传 / 删除微云歌曲未随协议移植（只读浏览）；
- "最近播放"由本地播放历史提供（QQ 网页协议无对应接口）。

## 特别鸣谢

- **[youshen2/MeloX](https://github.com/youshen2/MeloX)** —— 本项目的主体：
  原生 SwiftUI 界面与 Liquid Glass 交互、播放引擎、BeatNet 自动混音、
  文字 PV 与逐字歌词渲染体系。MeloX 及其上游的完整致谢链见其仓库。
- **[Wow-CaiCai/Coda](https://github.com/Wow-CaiCai/Coda)** —— QQ 音乐协议层
  （请求签名、扫码登录、曲库 / 播放地址 / QRC 歌词解码）的纯 Swift 参考实现，
  本项目协议层移植自 Coda，文件级谱系见
  [docs/ThirdPartyNotices/QQMusicProtocolSources.md](docs/ThirdPartyNotices/QQMusicProtocolSources.md)。
- [mjhydri/BeatNet](https://github.com/mjhydri/BeatNet) —— BeatNet 节拍检测模型
  （Core ML 转换，见 `MeloXDesktop/Resources/Models/BeatNet/BeatNet-NOTICE.md`）。
- PV Tool 特效模板的原作者
  [DanteAlighieri13210914](https://github.com/DanteAlighieri13210914)。
- MeloX 上游引用的 [qier222/YesPlayMusic](https://github.com/qier222/YesPlayMusic)、
  [Lyricify](https://github.com/WXRIW/Lyricify-LyricsHelper) 等项目（其法律声明保留于
  应用内"关于"页面）。

## 许可证

- 主体代码：**[AGPL-3.0](LICENSE)**（融合 GPL-3.0 的 MeloX 与 AGPL-3.0 的 Coda，
  按 AGPL-3.0 发布）
- 文字 PV 模板 / 特效：[PV Tool Non-Commercial License](MeloX/Resources/PVTool-LICENSE.txt)，
  **非商业使用**，商业使用需另行授权（[商业许可说明](MeloX/Resources/PVTool-COMMERCIAL.md)）
- BeatNet 模型：按其原始署名使用
- QQ 音乐协议层移植：保留 Coda（AGPL-3.0）及其标注的更早 MIT 谱系

## 免责声明

本项目出于学习与研究目的开发。使用者应自行遵守所在地法律法规、QQ 音乐服务条款
以及音乐内容的版权要求。项目按许可证所述不提供担保；因使用本项目产生的风险由
使用者自行承担。
