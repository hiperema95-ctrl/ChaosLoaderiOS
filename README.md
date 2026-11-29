<div align="center">

<img src="ios/AppIcon.jpg" alt="ChaosLoaderiOS App Icon" width="128" height="128" />

# ChaosLoaderiOS

### *Native iOS Mod Manager Companion for EdgyiOS*

**Native iOS & iPadOS mod manager (SwiftUI · ActivityKit · Dynamic Island · Multi-Download Queue) developed by hiperema with Google AI Studio**

[![Platform](https://img.shields.io/badge/Platform-iOS%2017.0%2B%20%7C%20iPadOS%2017.0%2B-111111?style=for-the-badge&logo=apple&logoColor=white)](#compatible-devices)
[![Architecture](https://img.shields.io/badge/Stack-SwiftUI%20%2B%20ActivityKit%20(arm64)-0ea5e9?style=for-the-badge)](#how-it-was-developed)
[![Archives](https://img.shields.io/badge/Extract-.zip%20%7C%20.7z%20%7C%20.rar%20Native-10b981?style=for-the-badge)](#ios-exclusive-features)
[![Sideload](https://img.shields.io/badge/Sideload-Feather%20%7C%20LiveContainer-6366f1?style=for-the-badge)](#installation-on-iphone--ipad)
[![Assets](https://img.shields.io/badge/Copyrighted%20Assets-0%25%20Clean%20Repo-16a34a?style=for-the-badge)](#legal--copyright-notice)

<p>
  <a href="#ios-exclusive-features">iOS Features</a> •
  <a href="#compatible-devices">Compatible iPhone &amp; iPad</a> •
  <a href="#how-it-was-developed">How It Was Developed</a> •
  <a href="#github-resources--credits">GitHub Resources &amp; Credits</a> •
  <a href="#cloud-build-no-mac-required">No-Mac Cloud Build</a> •
  <a href="#installation-on-iphone--ipad">Installation</a> •
  <a href="ios/RELEASE_NOTES.md">Release v1.0.0</a> •
  <a href="LEGAL.md">Legal &amp; Licensing</a>
</p>

</div>

---

## Overview

**ChaosLoaderiOS** is the dedicated native iOS and iPadOS Mod Manager created by **hiperema** as the official companion app to **[EdgyiOS](https://github.com/hiperema95-ctrl/edgyios)** (*Shadow The Hedgehog Recompiled for iOS*, powered by [FoxWorkshop/ShadowRecomp](https://github.com/FoxWorkshop/ShadowRecomp)).

Built in pure **Swift 5.9 / SwiftUI** with a dedicated **WidgetKit / ActivityKit** extension, ChaosLoaderiOS lets you browse the live **GameBanana** ShadowRecomp mod catalog, trigger **1-Click `shthrmm:`** downloads directly from Safari, queue multiple downloads simultaneously with real-time **Dynamic Island** progress updates in the background, natively decompress `.zip`, `.7z`, and `.rar` (RAR4/RAR5) archives on-device, customize per-mod `configschema.xml` options, toggle ShadowRecomp built-in cheats, and export a ready-to-play `mods/` folder straight into **EdgyiOS** — without needing a Mac or PC.

> **Important — Zero Copyrighted Assets:** Neither this repository nor the generated `.ipa` contains any copyrighted game files, SEGA/Sonic Team audio, textures, ROMs, ISOs, or third-party mod binaries. The menu soundtrack was composed specifically using **Google Flow Music**, and all icons and UI graphics are original. Mods are downloaded directly by the user from **GameBanana** and remain the property of their respective creators. See [LEGAL.md](LEGAL.md) for the complete legal & licensing audit.

---

## iOS Exclusive Features

### 1. Live GameBanana Catalog & 1-Click Safari Install (`shthrmm:`)
- **Integrated GameBanana API v11 Browser:** Browse, sort (Most Downloaded, Most Liked, Newest, Latest Updated), filter by category, preview full screenshot galleries, or paste a direct GameBanana URL or Mod ID (e.g. `741459`) for instant lookup.
- **Native `shthrmm:` URL Scheme Handler:** Tap any **1-Click Install (SA Mod Manager / ShadowRecomp)** button in Safari on iPhone or iPad to launch ChaosLoaderiOS and start downloading the package automatically.

### 2. Multi-Download Queue & Real-Time Dynamic Island Live Activity
- **Multi-Download Queue Management:** Tap multiple mods to queue them cleanly without interrupting the active transfer. Pause any active download via `URLSessionDownloadTask.cancel(byProducingResumeData:)`, resume later, immediately promote a queued mod to the front, or remove individual items from the queue.
- **Real-Time Dynamic Island & Lock Screen Updates:** Displays live aggregate percentage across all queued/active downloads, transfer speed (`MB/s` / `KB/s`), active/total counter, and completion/failure status via `ChaosLoaderiOSWidgets.appex`.
- **Reliable Background Keep-Alive (`iTorrent`-Inspired Pulse Engine):** Uses a clean-room Swift 10-second `AVAudioSession` (`.mixWithOthers`) silent-pulse + `UIBackgroundTask` renewal loop paired with 4-second `ActivityKit` updates so background downloads and Dynamic Island percentages stay live without stalling or interrupting your music/podcasts.

### 3. Native On-Device Archive Extraction (`.zip`, `.7z`, `.rar` / RAR5)
- **Zero External Unarchiver Needed:** Automatically detects archive magic bytes and extracts mod archives natively on iOS arm64:
  - **`.zip`:** Pure Swift extractor powered by Apple's `Compression` framework (`COMPRESSION_ZLIB`).
  - **`.7z` (LZMA / LZMA2):** Powered by [OlehKulykov/PLzmaSDK](https://github.com/OlehKulykov/PLzmaSDK) (`v1.5.0`).
  - **`.rar` / RAR5:** Powered by [mtgto/Unrar.swift](https://github.com/mtgto/Unrar.swift) (`v0.5.4`, decompression-only via RARLAB UnRAR).
- **Smart `mod.ini` Detection & Safe Path Sanitization:** Automatically unwraps nested mod folders, blocks path-traversal entries (`..`), writes atomically via `NSFileCoordinator`, and verifies installed files on disk.

### 4. Full ShadowRecomp & EdgyiOS Mod Configuration
- **Load Order & Priority Management:** Reorder installed mods, toggle mods ON/OFF, filter by active/disabled state, and delete mods cleanly.
- **Native `configschema.xml` Editor:** Parses SA Mod Manager / ShadowRecomp `configschema.xml` schemas into interactive SwiftUI controls (toggles, pickers, sliders, text inputs) and writes standard `config.ini` files.
- **Built-In ShadowRecomp Cheats:** Toggle official ShadowRecomp codes (`QuickBoot`, `InfiniteLives`, `InfiniteAmmo`, `AllStagesUnlocked`, `EasyLastStoryUnlock`, `FillChaosControlGaugeOnInput`, `FillChaosBlastGaugeOnInput`, `AllPartnersCanHomingAttack`) saved straight into `Default.json` and `ModsConfig.toml`.
- **One-Tap Export to EdgyiOS:** Exports the complete `mods/` directory (including `mods/.modloader/profiles/Default.json`, `profiles.json`, and `ModsConfig.toml`) directly into **On My iPhone → EdgyiOS → ShadowRecomp** via the native iOS Files picker.

### 5. 10-Language Localization, Diagnostic Logs & Original BGM
- **10 Languages with Automatic System Detection:** English, Italian, Spanish, French, German, Portuguese, Japanese, Chinese (Simplified), Korean, and Russian — with automatic iOS device detection plus an in-app language switcher.
- **Built-In Diagnostic Logger (`ChaosLoaderiOS_debug.log`):** Records `URLSession`, download queue, `ActivityKit` Live Activity, and background keep-alive telemetry with 1-tap `ShareLink` export, copy, and clear controls inside the app.
- **Original Menu Soundtrack:** Features an original ambient cyber menu track created with **Google Flow Music**, with an instant mute/unmute toggle in the top bar.

---

## Compatible Devices

Minimum OS Requirement: **iOS 17.0+ / iPadOS 17.0+** · **arm64** (Apple Silicon / A-series).

### Compatible iPhones

| Series | Models | Dynamic Island Live Activity | Background Queue & Extraction |
| :--- | :--- | :--- | :--- |
| **iPhone 17 Series** | iPhone 17, 17 Air, 17 Pro, 17 Pro Max | Full Dynamic Island + Lock Screen | Full Support |
| **iPhone 16 Series** | iPhone 16, 16 Plus, 16 Pro, 16 Pro Max, 16e | Full Dynamic Island (16/Pro) · Lock Screen (16e) | Full Support |
| **iPhone 15 Series** | iPhone 15, 15 Plus, 15 Pro, 15 Pro Max | Full Dynamic Island + Lock Screen | Full Support |
| **iPhone 14 Series** | iPhone 14 Pro, 14 Pro Max · iPhone 14, 14 Plus | Dynamic Island (Pro) · Lock Screen (14/Plus) | Full Support |
| **iPhone 13 / 12 / 11 / SE** | All models running iOS 17.0+ | Lock Screen Live Activity | Full Support |

### Compatible iPads

| Series | Models | Live Activity | Background Queue & Extraction |
| :--- | :--- | :--- | :--- |
| **iPad Pro / Air / mini / iPad** | Any arm64 iPad running iPadOS 17.0+ | Lock Screen Live Activity | Full Support |

---

## How It Was Developed

**ChaosLoaderiOS** was designed, architected, and tested on real iOS hardware by **hiperema** (creator of **[EdgyiOS](https://github.com/hiperema95-ctrl/edgyios)**) in collaboration with **Google AI Studio**, using an automated **GitHub Actions macOS-15** cloud pipeline so no physical Mac is ever required to build or package the `.ipa`. The menu background music (`ios/Resources/bgm_menu.mp3`) was generated specifically for this app via **Google Flow Music**.

### Technical Architecture

```text
GitHub Actions (macos-15 arm64 Runner)
 ├── Fetch Swift Packages (PLzmaSDK v1.5.0 + Unrar.swift v0.5.4)
 ├── XcodeGen (ios/project.yml → ChaosLoaderiOS.xcodeproj)
 │     ├── Target 1: ChaosLoaderiOS.app (com.hiperema.chaosloader.ios)
 │     │     ├── SwiftUI Interface & 10-Language Localization
 │     │     ├── GameBanana API v11 Client & shthrmm: 1-Click Handler
 │     │     ├── Background URLSession Multi-Download Queue
 │     │     ├── BackgroundDownloadKeepAlive (10s Silent-Pulse Renewal Loop)
 │     │     ├── Native Archive Installer (.zip + PLzmaSDK .7z + Unrar .rar)
 │     │     ├── ShadowRecomp Profile & configschema.xml / config.ini Engine
 │     │     ├── AppDiagnosticLogger (Documents/ChaosLoaderiOS_debug.log)
 │     │     └── Original Google Flow Music BGM (bgm_menu.mp3)
 │     └── Target 2: ChaosLoaderiOSWidgets.appex (com.hiperema.chaosloader.ios.widgets)
 │           └── ActivityKit / WidgetKit Dynamic Island & Lock Screen Live Activity
 ├── actool (Opaque iPhone & iPad AppIcon → Assets.car)
 └── ldid Ad-Hoc Sign → ChaosLoaderiOS-iOS-v1.0.0-Unsigned.ipa (Feather & LiveContainer Ready)
```

> **Bonus Web / PWA Companion:** This repository also includes a Vite + React + TypeScript PWA preview (`npm run dev` / `npm run build`) sharing the same ShadowRecomp profile logic, multi-download queue model, and automated `node:test` verification suite.

---

## GitHub Resources & Credits

ChaosLoaderiOS builds on open-source standards, native decompression libraries, and community tools. Full licensing details are documented in [LEGAL.md](LEGAL.md).

| Project / Resource | Author / Organization | Role in ChaosLoaderiOS | License |
| :--- | :--- | :--- | :--- |
| **[EdgyiOS](https://github.com/hiperema95-ctrl/edgyios)** | **hiperema** (`hiperema95-ctrl`) | Target iOS game port, custom icon, and companion ecosystem designed alongside ChaosLoaderiOS | GPL-3.0 |
| **[ShadowRecomp](https://github.com/FoxWorkshop/ShadowRecomp)** | FoxWorkshop | Upstream recompilation engine & mod profile specification (`profiles.json`, `Default.json`, `ModsConfig.toml`) | GPL-3.0 (interoperability only; no code linked) |
| **[SA-Mod-Manager](https://github.com/X-Hax/SA-Mod-Manager)** | X-Hax | Standard `mod.ini`, `configschema.xml`, `config.ini` schema & `shthrmm:` 1-Click protocol convention | MIT |
| **[iTorrent](https://github.com/XITRIX/iTorrent)** | XITRIX | Architectural inspiration for the clean-room 10s silent-pulse `UIBackgroundTask` + real-time Live Activity keep-alive pattern | MIT (clean-room Swift implementation) |
| **[PLzmaSDK](https://github.com/OlehKulykov/PLzmaSDK)** (`v1.5.0`) | Oleh Kulykov & Igor Pavlov | Native on-device `.7z` (LZMA / LZMA2) archive decompression on iOS arm64 | MIT + LZMA SDK (Public Domain) |
| **[Unrar.swift](https://github.com/mtgto/Unrar.swift)** (`v0.5.4`) | mtgto & RARLAB (Alexander Roshal) | Native on-device `.rar` / RAR5 archive decompression on iOS arm64 (decompression-only) | MIT (Swift wrapper) + RARLAB Freeware UnRAR License |
| **[GameBanana API v11](https://gamebanana.com/)** | GameBanana | Public ShadowRecomp (`26416`) mod catalog, screenshots, metadata & user-initiated downloads | Third-Party Public API |
| **[XcodeGen](https://github.com/yonaskolb/XcodeGen)** | Yonas Kolb | Reproducible Xcode project generation from `ios/project.yml` in GitHub Actions | MIT |
| **[Feather](https://github.com/khcrysalis/Feather)** | khcrysalis | Recommended standalone iOS sideloading signer (enables Dynamic Island + Safari `shthrmm:` 1-Click) | GPL-3.0 (external tool) |
| **[LiveContainer](https://github.com/LiveContainer/LiveContainer)** | LiveContainer Team | Supported containerized iOS execution environment | AGPL-3.0 (external tool) |
| **Google AI Studio** | Google | AI-assisted co-development platform used by **hiperema** to engineer & test ChaosLoaderiOS | Development Tool |
| **Google Flow Music** | Google | Original ambient menu background track (`bgm_menu.mp3` / *Cyber Menu Ambient Beat*) | Original Generated Audio |

---

## Cloud Build (No Mac Required)

You can build a fresh unsigned `.ipa` directly from GitHub in ~3–5 minutes using GitHub Actions — **no Mac required**:

1. **Fork** this repository on GitHub.
2. Open the **Actions** tab and select **`Build ChaosLoaderiOS Unsigned IPA (No-Mac Cloud Builder)`** (`.github/workflows/build-ios-ipa.yml`).
3. Click **Run workflow**:
   - **`build_configuration`:** `Release` (default) or `Debug`
   - **`publish_release`:** Toggle `true` if you also want the workflow to create a GitHub Release automatically.
4. Once the `macos-15` job finishes, download the **`ChaosLoaderiOS-iOS-Unsigned-IPA`** artifact containing:
   - `ChaosLoaderiOS-iOS-v1.0.0-Unsigned.ipa`
   - `ChaosLoaderiOS-iOS-v1.0.0-Unsigned.ipa.sha256`

---

## Installation on iPhone & iPad

> **Tip:** Both **Feather** and **LiveContainer** are supported. For full **Dynamic Island Live Activities** and **Safari `shthrmm:` 1-Click Install**, standalone installation with **Feather** (or another iOS signer that signs embedded `.appex` extensions) is recommended.

### Option A — Standalone Install with Feather (Recommended)
1. Download `ChaosLoaderiOS-iOS-v1.0.0-Unsigned.ipa` from Releases or GitHub Actions Artifacts.
2. Import the `.ipa` into **[Feather](https://github.com/khcrysalis/Feather)** on your iPhone or iPad.
3. Sign and install the app (ensure the embedded **`ChaosLoaderiOSWidgets.appex`** extension is signed alongside the main app so **Dynamic Island** works).
4. Open **ChaosLoaderiOS**, download & configure your mods from the **Mod Catalog** or Safari (`shthrmm:` 1-Click), tap **Save**, and export the `mods/` folder to **On My iPhone → EdgyiOS → ShadowRecomp**.

### Option B — Running inside LiveContainer
1. Download `ChaosLoaderiOS-iOS-v1.0.0-Unsigned.ipa` on your iPhone or iPad.
2. Open **[LiveContainer](https://github.com/LiveContainer/LiveContainer)** → tap **`+`** → select the `.ipa` file to import **ChaosLoaderiOS**.
3. Launch **ChaosLoaderiOS**, download & configure your mods, then export the `mods/` folder into your **EdgyiOS** container (`LiveContainer / Data / Application / <EdgyiOS-UUID> / Documents / ShadowRecomp`).
4. Note: Due to iOS extension sandboxing inside containers, Live Activities (`ChaosLoaderiOSWidgets.appex`) and custom URL schemes (`shthrmm:`) require standalone signing (Option A).

---

## Legal & Copyright Notice

**ChaosLoaderiOS** is a free, open-source, non-commercial utility containing **zero copyrighted game files, zero SEGA/Sonic audio or artwork, and zero third-party mod packages**.

- Original ChaosLoaderiOS source code is licensed under the **MIT License** (chosen specifically for full legal compatibility with all linked decompression libraries, including **PLzmaSDK** and **RARLAB's Freeware UnRAR License**).
- The RAR decompression module (`Unrar.swift` / RARLAB UnRAR) is used strictly for **decompression only** and never to recreate the RAR compression algorithm.
- *Shadow the Hedgehog*, *Sonic the Hedgehog*, *SEGA*, and *Sonic Team* are registered trademarks of **SEGA CORPORATION**. ChaosLoaderiOS is not affiliated with or endorsed by SEGA, Apple, or GameBanana.

Please read **[LEGAL.md](LEGAL.md)** in full before using, distributing, or contributing to this project.

---

<div align="center">

**Made with ❤️ for the EdgyiOS & ShadowRecomp community by hiperema**

</div>
