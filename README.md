<div align="center">
  <img src="SwiftCraftLauncher/Assets.xcassets/AppIcon.appiconset/mac256pt2x.png" alt="SwiftCraftLauncher" width="128" height="128">
  
  # Swift Craft Launcher
  
  **A lightweight, native Minecraft launcher for macOS, built with Swift and SwiftUI.**
  
  [![latest-release](https://img.shields.io/github/v/release/suhang12332/Swift-Craft-Launcher?label=latest-release&logo=github)](https://github.com/suhang12332/Swift-Craft-Launcher/releases/latest)
  [![Downloads](https://img.shields.io/github/downloads/suhang12332/Swift-Craft-Launcher/total?label=Downloads&logo=github)](https://github.com/suhang12332/Swift-Craft-Launcher/releases)
  [![Stars](https://img.shields.io/github/stars/suhang12332/Swift-Craft-Launcher?style=flat&logo=github)](https://github.com/suhang12332/Swift-Craft-Launcher/stargazers)
  [![License: AGPL v3](https://img.shields.io/badge/License-AGPL%20v3-blue.svg?logo=gnu)](https://www.gnu.org/licenses/agpl-3.0)
  [![QQ Group](https://img.shields.io/badge/QQ%20Group-1057517524-blue.svg?logo=qq)](https://qm.qq.com/cgi-bin/qm/qr?k=1057517524)
  [![Discord](https://img.shields.io/badge/Discord-7289DA.svg?logo=discord)](https://discord.gg/gYESVa3CZd)

  
  [Website](https://swift-craft-launcher-web.pages.dev) • [Download](https://github.com/suhang12332/Swift-Craft-Launcher/releases/latest) • [Documentation](https://github.com/suhang12332/Swift-Craft-Launcher/wiki) • [Repowise Documentation](https://repowise.dev/repo/suhang12332/swift-craft-launcher)
  
  **English** | [简体中文](doc/README_zh-CN.md) | [繁體中文](doc/README_zh-TW.md)
</div>

## Overview

Swift Craft Launcher is a native macOS Minecraft launcher built with SwiftUI, offering a streamlined and efficient gaming experience. Designed for modern macOS systems, it provides comprehensive mod loader support, Microsoft account authentication, and intuitive game management.

## Why Make Swift Craft Launcher?

The Mac has plenty of Minecraft launchers already, and for most people one of them will be enough. What they don't offer is what this project wanted from a launcher on macOS:

- A native app that behaves like a system-level macOS application, tuned for macOS rather than being a cross-platform program that happens to run on it
- Deep integration with the system: native windows, menus and controls, Microsoft account sign-in, and native skin rendering

Swift Craft Launcher isn't being built to strictly compete with the other launchers out there. It exists as an addition to that market.

![Mod List](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/mod-list-fabulously-optimized.png)

| **Create Instance** | **Install Mod (Global Resource)** |
| :---: | :---: |
| ![Create Instance](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/new-instance-dialog.png) | ![Install Mod (Global Resource)](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/add-mod-xaeros-world-map.png) |
| **Install Mod (Specific Game)** | **Download Modpack** |
| ![Install Mod (Specific Game)](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/add-mod-xaeros-minimap.png) | ![Download Modpack](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/download-modpack-fabulously-optimized.png) |
| **Import Modpack** | **Export Modpack** |
| ![Import Modpack](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/import-modpack-dialog.png) | ![Export Modpack](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/export-modpack-dialog.png) |
| **Microsoft Login** | **Skin Manager** |
| ![Microsoft Login](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/add-microsoft-account-login.png) | ![Skin Manager](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/skin-manager.png) |


## System Requirements

- **macOS**: 14.4 or later

## Installation

### Using Homebrew Tap (Recommended)
```bash
# Method 1: One-command install
brew install --cask suhang12332/swiftcraftlauncher/swift-craft-launcher

# Method 2: Add Tap then install
brew tap suhang12332/swiftcraftlauncher
brew install --cask swift-craft-launcher
```

### GitHub Release
Download the latest version from [GitHub Releases](https://github.com/suhang12332/Swift-Craft-Launcher/releases/latest).

## Changelog

See the [Version History](https://github.com/suhang12332/Swift-Craft-Launcher/releases) for a detailed list of changes in each release.

## License

This project is licensed under the GNU Affero General Public License v3.0. See [LICENSE](LICENSE) for details.

**Additional Terms**: This project includes additional terms requiring source attribution and governing the naming of modified versions. See:
- [简体中文](doc/ADDITIONAL_TERMS_zh-CN.md)
- [繁體中文](doc/ADDITIONAL_TERMS_zh-TW.md)
- [English](doc/ADDITIONAL_TERMS.md)

## Acknowledgments

Special thanks to the following projects that have contributed to this launcher:

- **[Archify](https://github.com/Oct4Pie/archify)** - Universal binary optimization tool for macOS applications

- **[curseforge-fingerprint](https://github.com/meza/curseforge-fingerprint)** - CurseForge mod file fingerprinting algorithm binding
