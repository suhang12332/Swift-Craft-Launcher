<div align="center">
  <img src="../SwiftCraftLauncher/Assets.xcassets/AppIcon.appiconset/mac256pt2x.png" alt="SwiftCraftLauncher" width="128" height="128">
  
  # Swift Craft Launcher
  
  **一款輕量、原生的 macOS Minecraft 啟動器，基於 Swift 與 SwiftUI 構建。**
  
  [![latest-release](https://img.shields.io/github/v/release/suhang12332/Swift-Craft-Launcher?label=latest-release&logo=github)](https://github.com/suhang12332/Swift-Craft-Launcher/releases/latest)
  [![Downloads](https://img.shields.io/github/downloads/suhang12332/Swift-Craft-Launcher/total?label=Downloads&logo=github)](https://github.com/suhang12332/Swift-Craft-Launcher/releases)
  [![Stars](https://img.shields.io/github/stars/suhang12332/Swift-Craft-Launcher?style=flat&logo=github)](https://github.com/suhang12332/Swift-Craft-Launcher/stargazers)
  [![License: AGPL v3](https://img.shields.io/badge/License-AGPL%20v3-blue.svg?logo=gnu)](https://www.gnu.org/licenses/agpl-3.0)
  [![QQ群](https://img.shields.io/badge/QQ%E7%BE%A4-1057517524-blue.svg?logo=qq)](https://qm.qq.com/cgi-bin/qm/qr?k=1057517524)
  [![Discord](https://img.shields.io/badge/Discord-7289DA.svg?logo=discord)](https://discord.gg/gYESVa3CZd)

  
  [官網](https://swift-craft-launcher-web.pages.dev) • [下載](https://github.com/suhang12332/Swift-Craft-Launcher/releases/latest) • [文檔](https://github.com/suhang12332/Swift-Craft-Launcher/wiki) • [Repowise 文檔](https://repowise.dev/repo/suhang12332/swift-craft-launcher)
  
  [English](../README.md) | [简体中文](README_zh-CN.md) | **繁體中文**
</div>

## 專案概述

Swift Craft Launcher 是一款採用 SwiftUI 構建的原生 macOS Minecraft 啟動器，提供流暢高效的遊戲體驗。專為現代 macOS 系統設計，整合全面的模組載入器支援、Microsoft 帳戶認證和直觀的遊戲管理功能。

## 為什麼要做 Swift Craft Launcher？

Mac 上已經有不少 Minecraft 啟動器，對大多數人來說，其中一個就夠用了。但它們沒有提供這個專案在 macOS 上想要的東西：

- 一個像 macOS 系統級應用程式那樣運作的原生應用程式，為 macOS 調校，而不是恰好能跑在 macOS 上的跨平台程式
- 和系統深度結合：原生的視窗、選單和控制項，Microsoft 帳戶登入，原生皮膚渲染

Swift Craft Launcher 並不是要跟市面上的其他啟動器正面競爭，它只是這個市場裡的一個補充。

![模組列表](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/mod-list-fabulously-optimized.png)

| **新增實例** | **安裝模組（全域資源）** |
| :---: | :---: |
| ![新增實例](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/new-instance-dialog.png) | ![安裝模組（全域資源）](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/add-mod-xaeros-world-map.png) |
| **安裝模組（指定遊戲）** | **下載整合包** |
| ![安裝模組（指定遊戲）](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/add-mod-xaeros-minimap.png) | ![下載整合包](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/download-modpack-fabulously-optimized.png) |
| **匯入整合包** | **匯出整合包** |
| ![匯入整合包](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/import-modpack-dialog.png) | ![匯出整合包](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/export-modpack-dialog.png) |
| **微軟帳號登入** | **皮膚管理** |
| ![微軟帳號登入](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/add-microsoft-account-login.png) | ![皮膚管理](https://raw.githubusercontent.com/suhang12332/Swift-Craft-Launcher-Assets/refs/heads/main/imagebed/readme/skin-manager.png) |


## 系統要求

- **macOS**: 14.4 或更高版本

## 安裝方式

### 使用 Homebrew Tap（推薦）
```bash
# 方法 1：一鍵安裝
brew install --cask suhang12332/swiftcraftlauncher/swift-craft-launcher

# 方法 2：新增 Tap 後安裝
brew tap suhang12332/swiftcraftlauncher
brew install --cask swift-craft-launcher
```

### GitHub Release
從 [GitHub Releases](https://github.com/suhang12332/Swift-Craft-Launcher/releases/latest) 下載最新版本。

## 更新日誌

查看 [版本歷史](https://github.com/suhang12332/Swift-Craft-Launcher/releases) 了解各版本的詳細更新內容。

## 開源協議

本專案採用 GNU Affero General Public License v3.0 開源授權。詳細資訊請查看 [LICENSE](../LICENSE) 檔案。

**附加條款**：本專案包含附加條款，要求聲明來源並規範修改版本的命名。詳細資訊請查看：
- [简体中文](ADDITIONAL_TERMS_zh-CN.md)
- [繁體中文](ADDITIONAL_TERMS_zh-TW.md)
- [English](ADDITIONAL_TERMS.md)

## 致謝

特別感謝以下專案對本啟動器的貢獻：

- **[Archify](https://github.com/Oct4Pie/archify)** - macOS 應用程式通用二進位最佳化工具

- **[curseforge-fingerprint](https://github.com/meza/curseforge-fingerprint)** - CurseForge 模組檔案指紋演算法封裝
