# Legal Notice, Licensing & Disclaimers — ChaosLoaderiOS

**Project:** ChaosLoaderiOS — Native iOS Mod Manager Companion for EdgyiOS & KronosiOS  
**Creator & Maintainer:** hiperema (`hiperema95-ctrl`)  
**Bundle Identifiers:** `com.hiperema.chaosloader.ios` · `com.hiperema.chaosloader.ios.widgets`  
**Version:** v1.1.0  

---

## 1. Zero Copyrighted Assets & Anti-Piracy Policy

This GitHub repository and any `.ipa` package produced by its CI workflow **do not contain any copyrighted game data** from *Shadow the Hedgehog (2005)*, *Sonic the Hedgehog (2006)*, any other commercial video game, or any third-party mod author. Specifically, the following materials are **never included in this repository, bundled inside the `.ipa`, or hosted/re-distributed by ChaosLoaderiOS**:

- Original console executables (`default.xbe`, `default.xex`);
- Disc images (`*.iso`, `*.xiso`);
- Commercial game archives, textures, 3D models, level geometry, voice lines, official soundtracks, or video cutscenes (`*.afs`, `*.one`, `*.txd`, `*.adx`, `*.sfd`, `*.arc`, `*.xma`, `*.wmv`, etc.);
- Third-party community mod archives (`*.zip`, `*.7z`, `*.rar`) or mod binaries (`*.dll`). *(When a user browses the in-app catalog, ChaosLoaderiOS acts solely as an independent client — like a web browser or SA Mod Manager — initiating a direct download from GameBanana's servers on the user's behalf; see Section 3.)*

The repository `.gitignore` explicitly blocks these file extensions as well as vendored packages (`ios/Vendor/`), build outputs, and diagnostic log files to prevent accidental commits.

**Zero tolerance for piracy:** ChaosLoaderiOS is strictly a mod manager utility designed to organize user-installed mods for **[EdgyiOS](https://github.com/hiperema95-ctrl/edgyios)** and **[KronosiOS](https://github.com/hiperema95-ctrl/KronosiOS)**, which themselves require files extracted from your own legally owned copies of *Shadow the Hedgehog (2005)* or *Sonic the Hedgehog (2006)*. Any issue, discussion, comment, or pull request requesting or linking to copyrighted ROMs, ISOs, XISOs, `.xbe`/`.xex` binaries, or extracted commercial game assets will be deleted immediately.

---

## 2. Original Audio & Visual Assets Provenance

A complete audit of every bundled media file in this repository confirms zero copyrighted SEGA, Sonic Team, or commercial third-party media is included:

- **Menu Background Music (`ios/Resources/bgm_menu.mp3` & `public/assets/bgm_menu.mp3`):** Both files are byte-for-byte identical original ambient instrumental tracks (*Cyber Menu Ambient Beat*) generated specifically for ChaosLoaderiOS using **Google Flow Music**. No SEGA or Sonic official soundtrack audio is present anywhere in this repository or its `.ipa` builds.
- **App Icon & PWA Icons (`ios/AppIcon.jpg`, `public/icon.svg`, `public/pwa-*.png`, `public/apple-touch-icon.png`):** Original artwork created specifically for ChaosLoaderiOS.
- **Companion Game Icons (`public/assets/edgyios-logo.jpg`, `public/assets/kronosios-logo.jpg`):** Original custom icons authored by **hiperema** for the companion **[EdgyiOS](https://github.com/hiperema95-ctrl/edgyios)** and **[KronosiOS](https://github.com/hiperema95-ctrl/KronosiOS)** repositories.
- **Web Companion Artwork (`src/assets/images/*.jpg`):** Original AI-generated abstract/backdrop illustrations containing zero official SEGA logos, trademarks, or copyrighted characters.
- **UI Sound Effects:** Synthesized procedurally in real time using native math/audio APIs (`AVAudioEngine` / Web Audio API) with zero sampled commercial sound effects.

---

## 3. Third-Party Mod Hosting & GameBanana API Disclaimer

- ChaosLoaderiOS queries public read-only endpoints of the **GameBanana API v11** (game catalog ID `26416` for ShadowRecomp / EdgyiOS, and merged IDs `23176` & `6836` for MarathonRecomp / Sonic '06 / KronosiOS) and handles user-triggered **`shthrmm:`**, **`sonic06mm:`**, and **`hedgemm:`** 1-Click install links initiated by the user in Safari.
- ChaosLoaderiOS **does not host, mirror, re-upload, or claim ownership** of any mod listed on GameBanana. All mods, screenshots, descriptions, and downloadable archives remain the sole property and responsibility of their respective authors on [GameBanana](https://gamebanana.com/).
- Users are solely responsible for verifying that any third-party mod they choose to download and install complies with applicable laws and the mod author's individual license terms.

---

## 4. Trademarks & Non-Affiliation Disclaimer

**ChaosLoaderiOS** is an independent, free, non-commercial open-source utility. It is **not affiliated with, endorsed by, authorized by, or associated with** any of the following trademark holders:

- *Shadow the Hedgehog*, *Sonic the Hedgehog*, *Sonic Adventure*, *SEGA*, and *Sonic Team* are registered trademarks of **SEGA CORPORATION**.
- *Apple*, *iPhone*, *iPad*, *iOS*, *iPadOS*, *Dynamic Island*, *Swift*, *SwiftUI*, *ActivityKit*, *WidgetKit*, and *Xcode* are registered trademarks of **Apple Inc.**
- *GameBanana* is a trademark of **GameBanana**.
- *RAR* and *UnRAR* are trademarks of **win.rar GmbH / Alexander Roshal (RARLAB)**.
- *Google*, *Google AI Studio*, and *Google Flow Music* are trademarks of **Google LLC**.

All product names, trademarks, and registered trademarks are used solely for descriptive and interoperability identification purposes.

---

## 5. Upstream Attribution, Companion Relationship & Clean-Room Engineering

- **EdgyiOS & KronosiOS Companions:** ChaosLoaderiOS is created and maintained by **hiperema**, the same creator and maintainer of **[EdgyiOS](https://github.com/hiperema95-ctrl/edgyios)** (`com.hiperema.edgyios.ios`) and **[KronosiOS](https://github.com/hiperema95-ctrl/KronosiOS)** (`com.hiperema.kronosios`). ChaosLoaderiOS operates under its own completely separate bundle identifiers (`com.hiperema.chaosloader.ios` and `com.hiperema.chaosloader.ios.widgets`).
- **ShadowRecomp & MarathonRecomp Interoperability (No Linked GPL Code):** ChaosLoaderiOS does **not** incorporate, compile, or link any C++ source code from [FoxWorkshop/ShadowRecomp](https://github.com/FoxWorkshop/ShadowRecomp) (GPL-3.0) or [sonicnext-dev/MarathonRecomp](https://github.com/sonicnext-dev/MarathonRecomp) (GPL-3.0). It strictly reads and writes plain-text/JSON/TOML/INI/XML configuration metadata (`profiles.json`, `Default.json`, `ModsConfig.toml`, `mod.ini`, `configschema.xml`, `config.ini`) for data interoperability. Built-in cheat identifiers (`QuickBoot`, `InfiniteLives`, `BootDirectlyToTitle`, `DisableLives`, etc.) are string keys only; ChaosLoaderiOS contains no game executable patches or memory hooks.
- **SA Mod Manager / HMM Standards:** Metadata parsing (`mod.ini`, `configschema.xml`, `config.ini`) and `shthrmm:` / `sonic06mm:` / `hedgemm:` URI parsing follow open community conventions established by [X-Hax/SA-Mod-Manager](https://github.com/X-Hax/SA-Mod-Manager) (MIT License) and GameBanana 1-Click handlers.
- **Clean-Room Background Keep-Alive (`iTorrent` Architectural Credit):** The real-time Dynamic Island background renewal engine (`BackgroundDownloadKeepAlive` in `ios/Sources/DownloadLiveActivityManager.swift`) is an original clean-room Swift implementation using standard Apple `AVAudioSession`, `AVAudioPlayer`, and `UIBackgroundTask` APIs, inspired by the documented silent-pulse keep-alive architecture of [XITRIX/iTorrent](https://github.com/XITRIX/iTorrent) (MIT License). Zero source files were copied from `iTorrent`.

---

## 6. AI-Assisted Development Disclosure

**ChaosLoaderiOS** was designed, integrated, and tested on real iOS devices by **hiperema** with AI-assisted development support from **Google AI Studio**, and its original ambient menu soundtrack (`bgm_menu.mp3`) was generated using **Google Flow Music**. All source code, build workflows, archive-extraction bindings, and legal documentation were reviewed and verified by the maintainer prior to publication.

---

## 7. Open-Source Licensing & Third-Party Components

### ChaosLoaderiOS Original Source Code — MIT License

All original source code authored for **ChaosLoaderiOS** (SwiftUI app, WidgetKit Live Activity extension, PureSwiftZipExtractor, Web/PWA companion, and GitHub Actions workflow) is released under the **MIT License**:

> Copyright (c) 2026 hiperema
>
> Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:
>
> The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.
>
> THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

*(Note: Licensing ChaosLoaderiOS under the permissive **MIT License** rather than a copyleft GPL license ensures full legal compatibility when statically linking third-party decompression libraries in the iOS binary, specifically **RARLAB's Freeware UnRAR License** described below.)*

### Mandatory RARLAB UnRAR License Notice

ChaosLoaderiOS links [mtgto/Unrar.swift](https://github.com/mtgto/Unrar.swift) at build time to enable on-device `.rar` / RAR5 decompression. While the Swift wrapper is MIT-licensed, the underlying portable C++ **UnRAR** source code (`Sources/Cunrar/`) is Copyright © Alexander Roshal (RARLAB / win.rar GmbH) and governed by the **RARLAB Freeware UnRAR License**, which grants free redistribution in binaries subject to the following mandatory conditions:

1. The UnRAR source code is used **exclusively for decompression** of `.rar` archives.
2. The UnRAR source code **must NOT be used to re-create the RAR compression algorithm**, which is proprietary.
3. The origin of the UnRAR software must not be misrepresented.

### Complete Third-Party Components Inventory

#### Native iOS App & Build Pipeline

| Component | Upstream Repository | License | Usage |
| :--- | :--- | :--- | :--- |
| **PLzmaSDK** (`v1.5.0`) | [OlehKulykov/PLzmaSDK](https://github.com/OlehKulykov/PLzmaSDK) | MIT + LZMA SDK (Public Domain) | Linked at build time for `.7z` extraction |
| **Unrar.swift** (`v0.5.4`) | [mtgto/Unrar.swift](https://github.com/mtgto/Unrar.swift) | MIT (Swift) + RARLAB Freeware UnRAR License (C++) | Linked at build time for `.rar`/RAR5 extraction (decompression-only) |
| **XcodeGen** | [yonaskolb/XcodeGen](https://github.com/yonaskolb/XcodeGen) | MIT | CI build tool (`ios/project.yml` → `.xcodeproj`) |
| **ldid** | Procursus / Saurik | Public Domain / BSD-style | CI ad-hoc binary signing for unsigned `.ipa` |
| **Apple iOS SDK Frameworks** | SwiftUI, ActivityKit, WidgetKit, AVFoundation, Compression, UniformTypeIdentifiers | Apple SDK License | System frameworks on iOS 17.0+ |

#### Web / PWA Companion (`package.json`)

| Component | License | Usage |
| :--- | :--- | :--- |
| **React & React DOM** (`react`, `react-dom`) | MIT | Web companion UI framework |
| **Vite & @vitejs/plugin-react** | MIT | Development & production bundler |
| **vite-plugin-pwa** | MIT | Progressive Web App manifest & service worker |
| **Tailwind CSS** (`@tailwindcss/vite`) | MIT | Utility CSS styling |
| **Express** (`express`) | MIT | Local GameBanana API proxy server |
| **JSZip** (`jszip`) | MIT (dual MIT / GPL-3.0, used under MIT) | Client-side `.zip` import/export |
| **Lucide React** (`lucide-react`) | ISC | Vector UI icons |
| **Motion** (`motion`) | MIT | UI transitions & animations |
| **dotenv** (`dotenv`) | BSD-2-Clause | Local environment variable loader |

#### External Sideloading & Companion Ecosystem (Not Bundled)

| Project | Upstream Repository | License | Relationship |
| :--- | :--- | :--- | :--- |
| **EdgyiOS** | [hiperema95-ctrl/edgyios](https://github.com/hiperema95-ctrl/edgyios) | GPL-3.0 | Companion Shadow The Hedgehog port by **hiperema** (installed separately) |
| **KronosiOS** | [hiperema95-ctrl/KronosiOS](https://github.com/hiperema95-ctrl/KronosiOS) | GPL-3.0 | Companion Sonic '06 (MarathonRecomp) port by **hiperema** (installed separately) |
| **Feather** | [khcrysalis/Feather](https://github.com/khcrysalis/Feather) | GPL-3.0 | Optional user-side iOS signing tool (not bundled) |
| **LiveContainer** | [LiveContainer/LiveContainer](https://github.com/LiveContainer/LiveContainer) | AGPL-3.0 | Optional user-side iOS container app (not bundled) |

---

## 8. Disclaimer of Warranty, Limitation of Liability & Takedown Requests

### Warranty & Liability
This software is provided **"AS IS"**, without warranty of any kind, express or implied, including but not limited to the warranties of merchantability, fitness for a particular purpose, and non-infringement. In no event shall **hiperema**, upstream authors, or contributors be liable for any claim, damages, data loss, corrupted game saves, or other liability arising from the use of this software or third-party mods downloaded by the user. Always back up your `EdgyiOS / ShadowRecomp` and `KronosiOS / MarathonRecomp` saves and mod folders before applying major overhaul mods.

### Copyright & Takedown Requests
We respect the intellectual property rights of all creators and rights holders. If you are a copyright owner or authorized representative and believe that any material hosted directly within this repository infringes your rights, please open an issue or contact the maintainer (**hiperema**) via GitHub with specific details so the material can be reviewed and addressed promptly. For takedown requests concerning user-uploaded mods listed through the live GameBanana API, please contact [GameBanana](https://gamebanana.com/) directly, as ChaosLoaderiOS does not host those files.
