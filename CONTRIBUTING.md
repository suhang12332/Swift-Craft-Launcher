# Contributing Guide

English | [简体中文](doc/CONTRIBUTING.md) | [繁體中文](doc/CONTRIBUTING_zh-TW.md)

Welcome to **Swift Craft Launcher**! Thank you for wanting to contribute. Please read this guide first — it helps us collaborate smoothly and makes it easier for your contributions to be accepted.

### 1. Code of Conduct

Respect others: stay kind, constructive, and non-confrontational.

Open and inclusive: contributors from all backgrounds are welcome.

Clear communication: keep issue and PR descriptions as clear as possible to avoid misunderstandings.

---

### 2. Reporting Issues

When you find a bug or have a suggestion for improvement:

Open a new issue on GitHub.

Use a concise, descriptive title, for example:

"[BUG] Crash on launch on macOS 14.1 – Java path not found"

Include:

OS version (macOS + version number)

Swift Craft Launcher version (release or commit hash)

What you did → what you expected → what actually happened

Error logs or screenshots, if possible

---

### 3. Contributing Code (Pull Request) Workflow

Make sure you have forked the project and synced the latest `dev` branch from the upstream repo into your fork.

Create a feature branch from the latest `dev`:

```
dev → feature/your-description
```

For example: `feature/fix-java-path` or `feature/add-mod-support`.

Make your changes on the feature branch. Keep each change focused on one thing — small and well-defined.

Write clear commit messages:

Explain clearly what you did, in English or a mix of Chinese and English

Start with a verb, such as "Fix …", "Add …", "Improve …", etc.

After local testing passes, push the branch to your fork.

Open a PR on GitHub: base repository is the upstream repo, base branch is `dev`, compare branch is your feature branch.

In the PR description, include:

Why this change is needed

What changed

Screenshots or logs, if applicable

Wait for review. Maintainers may suggest changes — please address feedback patiently.

---

### 4. Code Style and Quality

This project uses [SwiftLint](https://github.com/realm/SwiftLint) for code style checking. Please make sure your code passes lint before submitting.

#### 4.1 Running SwiftLint and SwiftFormat Locally

```bash
# Install (if not already installed)
brew install swiftlint
brew install swiftformat

# Run SwiftLint
swiftlint lint 2>&1 | grep "warning:" | sed 's/.*(\(.*\))/\1/' | sort | uniq -c | sort -rn

# Run SwiftFormat (auto-format all files)
swiftformat . --swift-version 6.1

# Check only modified files (recommended, faster)
git diff --cached --name-only | grep '\.swift$' | xargs swiftformat
```

Full configuration is in `.swiftlint.yml` at the project root.

#### 4.2 Unused Code Detection with outskirts

This project uses [outskirts](https://github.com/tiny-earth-moon/outskirts) to detect unused declarations. CI runs it with `--strict`, so any finding fails the build.

Configuration is in `.outskirts.yml` at the project root:

- `project` / `schemes`: the Xcode project and schemes to index
- `retain_public`: keep all `public` declarations
- `retain_codable_properties` / `retain_equatable_properties`: keep properties synthesized by `Codable` / `Equatable` conformance
- `retain_objc_accessible`: keep `@objc` accessible members
- `disable_unused_localized_string_analysis`: skip checks on localized strings

Run it locally before pushing (CI uses version 3.32.0):

```bash
version=3.32.0
base="https://github.com/tiny-earth-moon/outskirts/releases/download/$version"
curl -fsSL "$base/outskirts-$version-macos-arm64.tar.gz" -o /tmp/outskirts.tar.gz
mkdir -p /tmp/outskirts && tar xzf /tmp/outskirts.tar.gz -C /tmp/outskirts --strip-components=1

/tmp/outskirts/outskirts scan \
  --strict --verbose --disable-update-check \
  -- -skipPackagePluginValidation
```

Delete declarations that are genuinely unused. For false positives (reflection, `@objc` selectors, protocol witnesses), adjust the `retain_*` options in `.outskirts.yml` instead of removing code that is needed at runtime.

#### 4.3 Style Guidelines

- Language is Swift; UI uses SwiftUI. Follow Swift naming conventions (CamelCase, clear variable/function names)
- Add comments where appropriate: public APIs and complex logic should ideally be documented
- Follow the existing project structure — do not place files arbitrarily
- Write tests when appropriate, and make sure your changes do not break existing behavior
- Handle edge cases; avoid crashing on unexpected conditions
- If you must violate a rule, add `// swiftlint:disable:next <rule_name>` above the line and re-enable it afterwards

---

### 5. CI Requirements

All pull requests must pass the CI pipeline before merging. The CI runs the following checks:

- **SwiftLint**: Code must pass `swiftlint lint --strict` with no violations
- **SwiftFormat**: Code must be properly formatted. CI runs `swiftformat . --swift-version 6.1` and checks if any files were modified — if so, the CI fails. You must run `swiftformat .` locally before pushing.
- **Localization**: All localization strings must be complete across supported languages
- **Unit Tests**: All unit tests must pass
- **outskirts**: Unused-code scan must pass with `--strict` (see 4.2)

You can run these checks locally before pushing:

```bash
# SwiftLint
swiftlint lint --strict

# SwiftFormat (auto-format, then check)
swiftformat . --swift-version 6.1
# If the output shows "N/M files formatted" where N > 0, run again until 0/xxx files formatted

# Unit tests
xcodebuild test \
  -project SwiftCraftLauncher.xcodeproj \
  -scheme SwiftCraftLauncher \
  -destination 'platform=macOS' \
  -skipPackagePluginValidation \
  CODE_SIGNING_ALLOWED=NO
```

---

### 6. Branching Rules

`dev` is the main development branch. Features and fixes are merged here before release/packaging.

Create feature branches for new work and fixes from `dev`.

Always open PRs with `dev` as the base branch.

---

### 7. Local Development Environment

Use Xcode (version >= project requirement).

Ensure your local Swift version meets project requirements.

You may need to install the appropriate Java version (if launcher-related features depend on it).

Build, run, and manually test that everything works as expected.

### 7.1 Running Unit Tests

```bash
xcodebuild test \
  -project SwiftCraftLauncher.xcodeproj \
  -scheme SwiftCraftLauncher \
  -destination 'platform=macOS' \
  -skipPackagePluginValidation \
  CODE_SIGNING_ALLOWED=NO
```

Or use **Product → Test** (`⌘U`) in Xcode.
---

### 8. Merging and Releases

Maintainers will review PRs. If approved, changes are merged into `dev`.

When `dev` reaches a stable state or a release is planned, a release tag is created.

Before a release, testing is performed to confirm there are no major bugs.

---

### 9. Thank You!

Thank you for contributing your time and effort. Every issue, every PR, and every suggestion is valuable.
