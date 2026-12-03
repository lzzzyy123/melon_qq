# MeloX QQ

[简体中文](README.md) | [English](README.en.md)

[![License](https://img.shields.io/github/license/lzzzyy123/melon_qq)](https://github.com/lzzzyy123/melon_qq/blob/main/LICENSE)
[![Download](https://img.shields.io/github/v/release/lzzzyy123/melon_qq)](https://github.com/lzzzyy123/melon_qq/releases)
[![stars](https://img.shields.io/github/stars/lzzzyy123/melon_qq)](https://github.com/lzzzyy123/melon_qq/stargazers)

<p align="center">
  A native SwiftUI third-party QQ Music client for iPhone, iPad, and Mac
</p>

MeloX QQ is a **pure client with no backend**: the UI, playback engine, and lyric
effects come from [MeloX](https://github.com/youshen2/MeloX) (GPL-3.0), and the QQ
Music protocol layer is ported from [Coda](https://github.com/Wow-CaiCai/Coda)
(AGPL-3.0). Every request, signature, QR login, and QRC lyric decoding step runs
entirely on your device — no intermediate server involved.

> MeloX QQ is an unofficial open-source project. It is not affiliated with,
> endorsed by, or cooperating with Tencent / QQ Music. Interfaces may break as
> the QQ Music service evolves.

## Features

**Account & library**

- Three-channel QR login (QQ / WeChat / QQ Music app); credentials stay in the
  local keychain only
- Playlists: browse, create, subscribe, edit tracks (incl. "My Likes")
- Search across songs / artists / albums / playlists
- Recommendations, charts, new releases, cloud drive (Weiyun) playback, comments

**Playback**

- Multiple quality tiers (standard / 320k / lossless FLAC / Hi-Res) with
  automatic fallback based on account entitlements
- BeatNet-powered (Core ML) AutoMix beat-matched transitions
- 10-band equalizer, spatial audio, background playback, sleep timer

**Lyrics**

- QRC word-by-word lyrics with long-tone detection and romanization alignment
- Translation lines (QQ's `//` empty placeholders are filtered out)
- Text PV lyric effects, Skyline / Apple Music / EVA styles, artwork-derived
  flowing color background

**Pruned (NetEase-only, honestly not available):** private messages, podcasts,
Listen Together, and the Apple Watch app are not available on the QQ data
source; their entry points have been removed.

## Installation

### macOS

1. Download the `.dmg` from [Releases](https://github.com/lzzzyy123/melon_qq/releases)
   (Apple Silicon: `MeloX-QQ-macOS-Apple-Silicon.dmg`);
2. Open it and drag **MeloX QQ** into /Applications — **no developer account,
   no re-signing, yours forever**;
3. If Gatekeeper blocks the first launch ("cannot be verified"), run:

   ```bash
   xattr -cr "/Applications/MeloX QQ.app"
   ```

   or open **System Settings → Privacy & Security** and click **"Open Anyway"**.

### iOS

The iOS build is an **unsigned `.ipa`**; pick one of two ways:

1. **SideStore / AltStore sideloading** — install the `.ipa` with a free Apple
   ID. Free-account signatures expire **every 7 days** and need a Wi-Fi refresh;
   paid developer accounts last 1 year.
2. **Build with Xcode** (recommended) — clone the repo, open
   `MeloX.xcodeproj`, set your personal team under Signing & Capabilities for
   the `MeloX` target, then `Cmd+R` on your device.

### Requirements

- iOS / iPadOS 17.0+, macOS 15.0+
- Building from source: Xcode 16+ (Swift 5 language mode)

## Protocol tests

The QQ protocol layer ships with a standalone harness (77 tests / 10 suites):

```bash
bash Tools/QQMusicProtocolChecks/run.sh
```

covering request signing, QR login state, playlist read/write, play-URL
resolution, QRC lyric decoding goldens, and model adapter mapping.

## Known limitations

- Play URLs depend on QQ's vkey risk control; occasional quality downgrade or
  denial is expected
- Non-VIP accounts only get preview clips for VIP tracks
- Weiyun upload/delete is not ported (read-only browsing)
- "Recently played" is backed by local playback history (the QQ web protocol
  has no such endpoint)

## Acknowledgements

- **[youshen2/MeloX](https://github.com/youshen2/MeloX)** — the foundation of
  this project: native SwiftUI UI with Liquid Glass interactions, playback
  engine, BeatNet AutoMix, Text PV and word-timed lyric rendering. See its repo
  for the full upstream acknowledgement chain.
- **[Wow-CaiCai/Coda](https://github.com/Wow-CaiCai/Coda)** — the pure-Swift QQ
  Music protocol (signing, QR login, catalog / play URL / QRC decoding) this
  project's protocol layer is ported from; per-file lineage in
  [docs/ThirdPartyNotices/QQMusicProtocolSources.md](docs/ThirdPartyNotices/QQMusicProtocolSources.md).
- [mjhydri/BeatNet](https://github.com/mjhydri/BeatNet) — beat detection model
  (Core ML conversion).
- [DanteAlighieri13210914](https://github.com/DanteAlighieri13210914) — author
  of the PV Tool effect templates.
- Upstream MeloX references incl.
  [qier222/YesPlayMusic](https://github.com/qier222/YesPlayMusic) and
  [Lyricify](https://github.com/WXRIW/Lyricify-LyricsHelper) (legal notices are
  preserved in the in-app About page).

## License

- Main code: **[AGPL-3.0](LICENSE)** (combining GPL-3.0 MeloX and AGPL-3.0 Coda,
  distributed under AGPL-3.0)
- Text PV templates / effects: [PV Tool Non-Commercial
  License](MeloX/Resources/PVTool-LICENSE.txt) — non-commercial use only
  ([commercial licensing](MeloX/Resources/PVTool-COMMERCIAL.md))
- BeatNet model: used under its original attribution
- QQ protocol port: retains Coda (AGPL-3.0) and its earlier MIT lineage

## Disclaimer

This project is developed for learning and research purposes. Users must comply
with local laws, QQ Music's terms of service, and music copyright requirements.
Provided as-is, without warranty; use at your own risk.
