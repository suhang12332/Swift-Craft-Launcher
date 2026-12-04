# 贡献指南

[English](../CONTRIBUTING.md) | 简体中文 | [繁體中文](CONTRIBUTING_zh-TW.md)

欢迎你为 Swift Craft Launcher 贡献！谢谢你愿意参与。请先看这份指南，可以让我们协作更顺畅，也能让你的贡献更容易被接纳。

### 1. 行为准则 （Code of Conduct）

尊重他人：保持友善、建设性、不攻击。

开放与包容：欢迎各种背景的贡献者。

清晰沟通：Issue、PR 描述要尽量清楚，避免误解。

---

### 2. 如何报告问题（Issue）

当你发现 bug 或者有改进建议：

在 GitHub 上的 Issues 里新开一个 issue。

标题要简洁醒目，比如：

"[BUG] 启动时崩溃在 macOS 14.1 – Java 路径未找到"

内容包含：

操作系统版本（macOS + 版本号）

Swift Craft Launcher 的版本（release 或者 commit hash）

你做了什么 → 期望是什么 → 实际发生什么

如果可以的话，附上 error log 或者截图

---

### 3. 贡献代码（Pull Request）流程

确保你 Fork 了项目，并把原作者最新 dev 分支同步到你的仓库。

从最新的 dev 分支创建一个功能分支（feature branch）：

dev → feature/你的描述

例如 feature/fix-java-path 或 feature/add-mod-support。

在 feature 分支上做改动。改动内容应专注一件事情，尽量小而明确。

写清楚 commit message：

用英文或者中英文混合明确说明做了什么

用动词开头，比如 "Fix …", "Add …", "Improve …" 等

本地测试没问题之后，把分支 push 到你 fork 的仓库。

到 GitHub 上创建 PR，目标库（base repo）是原作者仓库，base 分支是 dev，compare 分支是你的 feature 分支。

在 PR 描述里包含：

为什么要做这个改动

改动是什么

如果可能，有效果截图或者 log

等待 Review，可能会有建议要改的地方，请耐心修改。

---

### 4. 代码风格和质量

本项目使用 [SwiftLint](https://github.com/realm/SwiftLint) 进行代码风格检查，提交前请确保代码通过 Lint。

#### 4.1 本地运行 SwiftLint 和 SwiftFormat

```bash
# 安装（若未安装）
brew install swiftlint
brew install swiftformat

# 运行 SwiftLint
swiftlint lint 2>&1 | grep "warning:" | sed 's/.*(\(.*\))/\1/' | sort | uniq -c | sort -rn

# 运行 SwiftFormat（自动格式化所有文件）
swiftformat . --swift-version 6.1

# 仅检查有改动的文件（推荐，速度快）
git diff --cached --name-only | grep '\.swift$' | xargs swiftformat
```

完整配置见项目根目录 `.swiftlint.yml`。

#### 4.2 使用 outskirts 检测未使用代码

本项目使用 [outskirts](https://github.com/tiny-earth-moon/outskirts) 检测未使用的声明。CI 以 `--strict` 模式运行，任何告警都会导致构建失败。

配置位于项目根目录 `.outskirts.yml`：

- `project` / `schemes`：需要索引的 Xcode 工程与 scheme
- `retain_public`：保留所有 `public` 声明
- `retain_codable_properties` / `retain_equatable_properties`：保留由 `Codable` / `Equatable` 合成的属性
- `retain_objc_accessible`：保留 `@objc` 可访问的成员
- `disable_unused_localized_string_analysis`：跳过本地化字符串的未使用检查

推送前可在本地运行（CI 使用 3.32.0 版本）：

```bash
version=3.32.0
base="https://github.com/tiny-earth-moon/outskirts/releases/download/$version"
curl -fsSL "$base/outskirts-$version-macos-arm64.tar.gz" -o /tmp/outskirts.tar.gz
mkdir -p /tmp/outskirts && tar xzf /tmp/outskirts.tar.gz -C /tmp/outskirts --strip-components=1

/tmp/outskirts/outskirts scan \
  --strict --verbose --disable-update-check \
  -- -skipPackagePluginValidation
```

确实未使用的声明请直接删除；若是误报（反射、`@objc` selector、协议见证等），请调整 `.outskirts.yml` 中的 `retain_*` 选项，不要删掉运行时仍然需要的代码。

#### 4.3 风格要点

- 语言是 Swift，UI 用 SwiftUI。请遵守 Swift 的命名规范（CamelCase、清晰的变量／函数名）
- 注释要合理：公共 API／复杂逻辑最好有注释
- 遵守已有的项目结构，不要把文件乱放
- 写测试（如果合适），确保改动没有破坏已有功能
- 注意处理 edge cases，异常情况不要崩溃
- 如果确实需要违反某条规则，在该行上方添加 `// swiftlint:disable:next <rule_name>`，并在后续恢复

---

### 5. CI 要求

所有 Pull Request 在合并前必须通过 CI 流水线检查。CI 包含以下内容：

- **SwiftLint**：代码必须通过 `swiftlint lint --strict`，不能有违规
- **SwiftFormat**：代码必须格式化正确。CI 会运行 `swiftformat . --swift-version 6.1` 并检查是否有文件被修改——如果有，CI 将失败。推送前请务必在本地运行 `swiftformat .`
- **本地化**：所有语言的本地化字符串必须完整
- **单元测试**：所有单元测试必须通过
- **outskirts**：未使用代码扫描必须通过 `--strict` 检查（见 4.2）

推送前可在本地运行以下检查：

```bash
# SwiftLint
swiftlint lint --strict

# SwiftFormat（自动格式化，然后检查）
swiftformat . --swift-version 6.1
# 如果输出显示 "N/M files formatted" 且 N > 0，请再次运行直到 0/xxx files formatted

# 单元测试
xcodebuild test \
  -project SwiftCraftLauncher.xcodeproj \
  -scheme SwiftCraftLauncher \
  -destination 'platform=macOS' \
  -skipPackagePluginValidation \
  CODE_SIGNING_ALLOWED=NO
```

---

### 6. 分支管理规则

dev 是开发主分支，用于合并所有功能／修复之后再发布／打包

新功能／修复请都基于 dev 分支创建 feature 分支

PR 永远以 dev 为 base 分支提交

---

### 7. 本地开发环境

使用 Xcode（版本 >= 项目要求）

确保本地 Swift 版本符合项目要求

可能要安装对应的 Java 版本（若启动器相关功能依赖）

编译、运行、手动测试功能是否一切正常

### 7.1 运行单元测试

```bash
xcodebuild test \
  -project SwiftCraftLauncher.xcodeproj \
  -scheme SwiftCraftLauncher \
  -destination 'platform=macOS' \
  -skipPackagePluginValidation \
  CODE_SIGNING_ALLOWED=NO
```

或在 Xcode 中使用 **Product → Test**（`⌘U`）。
---

### 8. 合并与发布

项目维护者会 Review PR，如果通过，会合并到 dev

当 dev 达到一个稳定状态或者准备发布版本时，会创建 release tag

发布版本前会进行测试确认，无重大 BUG

---

### 9. 感谢你！

感谢你愿意贡献时间、精力。每一个 issue、每一个 PR、每一点建议都很宝贵。
