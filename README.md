# CopyBrain

> Website: https://avinashbhatv.github.io/copybrain/ · Download: https://github.com/avinashbhatv/copybrain/releases/latest
> Source code is in [`app/`](app/); the website files are at the repo root.


### *Your clipboard, secured and supercharged.*

A lightweight, production-quality **macOS menubar clipboard manager** built with **Swift + SwiftUI, designed for developers.

> Created by **Avinash Bhat** · © 2026 - Avinash Bhat

---

### Mappings (key → value shortcuts)

Preferences → **Mappings** is a small editor: one `key=value` per line (`#` for comments, `\n` for a line break; values may contain `=`).

```
mail=me@example.com
url=https://10.0.0.1/some/very/long/path?x=1
```

Open CopyBrain (⇧⌘V) and type `mail` or `url` — the mapping appears at the top of the list (exact match first, then keys that start with what you typed) and is already highlighted, so **↵** pastes the full value. Matching is case-insensitive. Values are stored as plain text in Preferences.

The search box is focused automatically when the popup opens, so you can start typing straight away.

### Snippet variables, sensitive items and sharing

- **Variables:** snippets and mappings can contain placeholders that are filled in when you paste: `{{date}}` (2026-12-31), `{{time}}` (14:05), `{{datetime}}`, `{{weekday}}`, `{{timestamp}}`, `{{uuid}}` and `{{clipboard}}` (whatever is on the clipboard right now). Add a format after a colon: `{{date:dd MMM yyyy}}`, `{{time:h:mm a}}`. Write `\{{date}}` to keep the text literal. Unknown placeholders are left as written. Example mapping: `standup=Standup {{date}}\nYesterday: `.
- **Sensitive items:** right-click an entry → **Mark as Sensitive**. Its text is masked (••••••••) in the list, quick-shortcut bar and menus, it is left out of search, and it cannot be transformed or compared. When pasted it is flagged as concealed (so other clipboard tools skip it, including CopyBrain's own history) and the clipboard is cleared after a delay (**Preferences → Privacy → Sensitive Items**, default 30 seconds, only if you haven't copied something else meanwhile). Optionally require Touch ID or your password before pasting. Sensitive items are masked, **not encrypted**: they are still stored as plain text on your Mac.
- **Share with your team:** **Preferences → Mappings → Export…** saves your mappings and snippets to a `.copybrain.json` file; **Import…** merges a file from a teammate. Existing mappings are never overwritten (your key wins), a snippet whose name clashes is imported as "Name (imported)", and identical snippets are skipped. Sensitive snippets are left out of an export unless you tick the box.

### Smart paste, image text and compare

- **Smart paste transforms:** highlight an entry and press **⌥↵** (or **⌥-click** it) to paste it as JSON pretty/minify, Base64, URL encode/decode, camelCase/snake_case, sorted/unique lines, and more.
- **Screenshot OCR:** text in copied images is recognised on-device (Apple Vision, offline) and is searchable. **⌥-click** or **⌥↵** on an image to paste its text.
- **Visual diff:** press **⌘D** on one entry, move to another and press **⌘D** again (or use the right-click **Compare…** menu) to see a side-by-side diff with word-level highlights. Paste **A**, **B**, **Merged** or a **Diff** with keys 1–4.

## ✨ Features

### Core
- **Clipboard History** — Automatically monitors and stores clipboard entries (plain text & URLs)
- **Configurable Limit** — Store 50 to 2000 items (default: 200)
- **Persistent Storage** — SQLite-backed history that survives app restarts
- **Deduplication** — Same content copied again? Moves to top instead of creating duplicates. Text that differs only by leading/trailing spaces or line breaks counts as the same entry
- **Single instance** — Only one CopyBrain runs per user. Opening a second copy (for example from the DMG while it is already installed) just brings the running one forward, so entries are never recorded twice
- **Files are not captured by default** — Copying files in Finder is ignored, because a file copy can put the whole file on the clipboard and slow history down. Turn on *Preferences → General → Also capture files copied in Finder* to include them. Screenshots and images copied from apps always work
- **Privacy Controls** — Ignore specific apps (e.g., 1Password) and regex-based content exclusion
- **Source Tracking** — Records which app each clipboard entry came from

### Global Hotkey & UI
- **⇧⌘V** (Shift+Cmd+V) — Opens the clipboard picker popup. This is the default and can be changed in Preferences → General → Shortcut: click the box, press the new keys (at least one of ⌘ ⌃ ⌥), Esc cancels, Reset restores ⇧⌘V. If the shortcut is already taken, the previous one is restored.
- **Instant Search** — Fuzzy search bar filters history in real-time
- **Keyboard Navigation** — ↑↓ to navigate, ↵ to paste, Esc to close
- **Smart Positioning** — Popup appears near your mouse cursor
- **Auto-Paste** — Selecting an item automatically pastes it into the previously active app

### ⚡ Quick Shortcuts (⌘1-9)
- **Assign shortcuts** to your most-used clipboard items (username, password, API keys, etc.)
- Right-click any item → **"Assign Quick Shortcut (⌘1-9)…"** → press a number key
- When the popup is open, press **⌘1** through **⌘9** to instantly paste the assigned item
- Shortcut items show a **⌘N badge** in the list and a **Quick Shortcuts bar** at the top
- Shortcuts auto-favorite the item so they never expire
- Reassign anytime — the old assignment is automatically cleared

### Favorites & Snippets
- ⭐ **Star items** to keep them permanently (survive history truncation)
- 📌 **Pin items** to keep them at the top of the list
- 📝 **Named Snippets** — Save favorites as named snippets (e.g., "kubectl ctx", "jira template")
- Favorites accessible via menubar submenu with hover-expand

### Developer-Focused Features
- **Copy as JSON Escaped** — Right-click → Developer Actions → JSON escape
- **Copy as Base64** — Encode clipboard content to Base64
- **Trim Whitespace** — Strip leading/trailing whitespace
- **Open URL** — Directly open URL items in browser
- **Reveal Source App** — See which app content was copied from
- **Regex Exclusions** — Ignore OTPs, passwords, or any pattern you configure

### Menubar App
- Lives in your menu bar with a small brain icon (two hemispheres, matching the app icon)
- Menu items: Open (⇧⌘V), Snippets, Favorites, Preferences, Help & README, Clear History, Quit
- The README ships inside the DMG and inside the app (menu bar → **Help & README** opens it in TextEdit)
- Dynamic submenus for Snippets and Favorites

---

## 📥 Installation

### Option 1: PKG Installer (Recommended — Just Works!)

1. **Build the installer:**
   ```bash
   git clone https://github.com/yourusername/CopyBrain.git
   cd CopyBrain
   ./scripts/build-app.sh
   ```

2. **Install:**
   - Double-click the generated `CopyBrain-1.1.0.pkg`
   - Follow the installer prompts (Continue → Install)
   - Open CopyBrain from Applications / Launchpad

3. **Grant Accessibility permission** when prompted (required for paste to work).

> ⚠️ Builds are **not notarized** unless you set `SIGN_IDENTITY`, `INSTALLER_IDENTITY` and `NOTARY_PROFILE` (requires an Apple Developer account). Without them, macOS shows an "unidentified developer" warning on first launch: right-click the app → **Open**, or System Settings → Privacy & Security → **Open Anyway**.

### Option 2: DMG Installer (Alternative)

1. Double-click `CopyBrain-1.1.0.dmg`
2. Drag **CopyBrain.app** into the **Applications** folder
3. If macOS blocks it (unsigned build), run: `xattr -dr com.apple.quarantine /Applications/CopyBrain.app`
4. Open CopyBrain from Applications

### Option 3: Run from Terminal (Quick Dev Mode)

```bash
git clone https://github.com/yourusername/CopyBrain.git
cd CopyBrain
swift run CopyBrain
```

### Option 4: Open in Xcode

```bash
cd CopyBrain
open Package.swift
```
Set the scheme to `CopyBrain` and press **⌘R**.

---

## 📁 Project Structure

```
CopyBrain/
├── Package.swift                          # Swift Package Manager config
├── README.md
├── LICENSE
├── .gitignore
├── scripts/
│   └── build-app.sh                      # Builds .app + .pkg + .dmg
├── CopyBrain/
│   ├── Info.plist                         # App metadata (LSUIElement for menubar-only)
│   ├── CopyBrain.entitlements             # App entitlements
│   ├── App/
│   │   ├── CopyBrainApp.swift             # @main entry point
│   │   └── AppDelegate.swift              # NSApplicationDelegate, menubar setup
│   ├── Models/
│   │   ├── ClipboardItem.swift            # Core data model (with quickShortcut field)
│   │   └── AppPreferences.swift           # UserDefaults-backed preferences
│   ├── Storage/
│   │   ├── ClipboardStore.swift           # Protocol (abstract storage layer)
│   │   └── SQLiteClipboardStore.swift     # SQLite implementation
│   ├── Services/
│   │   ├── PasteboardMonitor.swift        # NSPasteboard change detection
│   │   ├── HotkeyManager.swift            # Global hotkey (Carbon Events, re-registers on change)
│   │   └── PasteService.swift             # Simulates Cmd+V paste
│   ├── ViewModels/
│   │   ├── ClipboardViewModel.swift       # Main popup ViewModel
│   │   └── PreferencesViewModel.swift     # Preferences ViewModel
│   ├── Views/
│   │   ├── Popup/
│   │   │   ├── PopupView.swift            # Main popup SwiftUI view
│   │   │   └── PopupWindowController.swift # NSPanel + keyboard shortcuts
│   │   ├── Preferences/
│   │   │   ├── PreferencesView.swift      # Preferences tabs UI
│   │   │   └── PreferencesWindowController.swift
│   │   └── Components/
│   │       └── ClipboardItemRow.swift     # Item row + shortcut badge + context menu
│   ├── Utilities/
│   │   ├── LaunchAtLoginHelper.swift      # SMAppService wrapper
│   │   └── StringTransformations.swift    # JSON, Base64, trim extensions
│   └── Resources/
└── CopyBrainTests/
    ├── SQLiteClipboardStoreTests.swift    # Storage + shortcuts tests (22 tests)
    ├── AppPreferencesTests.swift          # Preferences/exclusion tests
    ├── StringTransformationsTests.swift   # Developer feature tests
    └── ClipboardItemTests.swift           # Model tests (incl. shortcut label)
```

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────┐
│                    CopyBrainApp                      │
│                   (@main entry)                      │
└──────────┬──────────────────────────────┬────────────┘
           │                              │
    ┌──────▼──────┐              ┌────────▼────────┐
    │  AppDelegate │              │  PreferencesView │
    │  (MenuBar)   │              │  (Settings)      │
    └──────┬──────┘              └────────┬────────┘
           │                              │
    ┌──────▼──────────────┐      ┌────────▼──────────┐
    │  HotkeyManager      │      │ PreferencesVM     │
    │  (Carbon Events)    │      │                    │
    └──────┬──────────────┘      └────────┬──────────┘
           │                              │
    ┌──────▼──────────────┐      ┌────────▼──────────┐
    │  PopupWindowCtrl    │      │  AppPreferences    │
    │  (NSPanel + ⌘1-9)  │      │  (UserDefaults)    │
    └──────┬──────────────┘      └───────────────────┘
           │
    ┌──────▼──────────────┐
    │  ClipboardViewModel │◄──── MVVM
    │  (shortcuts, search)│
    └──────┬──────┬───────┘
           │      │
    ┌──────▼──┐ ┌─▼──────────────┐
    │ PopupView│ │PasteboardMonitor│
    │(SwiftUI) │ │(Timer-based)    │
    └─────────┘ └────────┬────────┘
                         │
                  ┌──────▼──────────┐
                  │ ClipboardStore   │◄── Protocol
                  │ (SQLite impl)   │
                  └─────────────────┘
```

**Design Pattern:** MVVM (Model-View-ViewModel)
- **Models** — Pure data structures (`ClipboardItem`, `AppPreferences`)
- **ViewModels** — Business logic, state management (`ClipboardViewModel`, `PreferencesViewModel`)
- **Views** — SwiftUI views bound to ViewModels
- **Storage** — Protocol-based abstraction (`ClipboardStore`) with SQLite implementation (swappable for CoreData/iCloud)

---

## 🔑 Permissions Required

### 1. Accessibility Permission (Required for Pasting)

CopyBrain needs **Accessibility** permission to simulate `Cmd+V` keystrokes for pasting into other apps.

**How to grant:**
1. Go to **System Settings → Privacy & Security → Accessibility**
2. Click the **+** button and add CopyBrain
3. Or: The app will prompt you on first launch — click "Open System Settings"

> Without this permission, the app will still record clipboard history, but auto-paste won't work.

### 2. No Sandbox

The app runs **without App Sandbox** to access:
- Global pasteboard monitoring
- Carbon Event hotkey registration
- CGEvent posting for paste simulation

---

## ⌨️ Keyboard Shortcuts

### Global (works anywhere)

| Hotkey | Action |
|--------|--------|
| **⇧⌘V** (Shift+Cmd+V) | Open/close the clipboard picker |

### Inside the Popup

| Hotkey | Action |
|--------|--------|
| **↑ / ↓** | Navigate items |
| **↵** (Enter) | Paste selected item |
| **⌘1** through **⌘9** | Instantly paste the item assigned to that shortcut |
| **Esc** | Close popup |

### How Quick Shortcuts Work

1. **Open the popup** with ⇧⌘V
2. **Right-click** any clipboard item
3. Select **"Assign Quick Shortcut (⌘1-9)…"**
4. An overlay appears — **press a number key (1-9)** to assign
5. The item now shows a **⌘N badge** and appears in the **Quick Shortcuts bar**
6. Next time the popup is open, just press **⌘1** (or whichever number) to paste instantly

**Example use case:** Assign your username to ⌘1 and password to ⌘2. Open popup → ⌘1 → username pasted → open popup → ⌘2 → password pasted. Lightning fast!

### How the Global Hotkey Works

The hotkey is registered using **Carbon Event APIs** (`RegisterEventHotKey`), which is the standard and most reliable method for system-wide hotkeys on macOS. This approach:

- Works even when the app is not focused
- Does **not** conflict with normal `Cmd+V` paste (different modifier combination)
- Uses keycode `9` (V key) with `shiftKey | cmdKey` modifiers

---

## 🧪 Running Tests

```bash
# Run all tests (37 tests)
swift test

# Run specific test class
swift test --filter SQLiteClipboardStoreTests

# Run specific test
swift test --filter testAssignShortcut
```

### Test Coverage

| Test File | Tests | What's Tested |
|-----------|-------|---------------|
| `SQLiteClipboardStoreTests` | 22 | CRUD, dedup, favorites, truncation, search, snippets, pinning, **shortcuts (assign, fetch, clear, reassign)** |
| `AppPreferencesTests` | 2 | Regex exclusion matching, ignored app detection |
| `StringTransformationsTests` | 6 | Base64 encode/decode, JSON escaping, URL detection, whitespace trimming |
| `ClipboardItemTests` | 7 | Model defaults, preview truncation, equality, content type, **shortcut labels** |

---

## 🔧 Configuration

### Preferences (⌘,)

| Setting | Default | Description |
|---------|---------|-------------|
| Max History Size | 200 | Number of items to keep (50–2000) |
| Keep History Between Restarts | ✅ On | Persist history in SQLite |
| Deduplicate | ✅ On | Move duplicate copies to top |
| Launch at Login | ❌ Off | Auto-start with macOS |
| Ignored Apps | Empty | Bundle IDs to ignore |
| Exclusion Patterns | Empty | Regex patterns to filter out |

### Privacy: Ignoring Sensitive Apps

Add bundle IDs of apps whose clipboard content should never be recorded:

```
com.1password.app
com.apple.keychainaccess
com.bitwarden.desktop
```

Use the **"Pick App"** button in Preferences to select from running apps.

### Exclusion Patterns (Regex)

Filter out sensitive content patterns:

```regex
^\d{6}$              # 6-digit OTP codes
password:\s*\S+      # Lines containing passwords
^eyJ[A-Za-z0-9]+     # JWT tokens
```

---

## 📦 Dependencies

| Package | Version | License | Purpose |
|---------|---------|---------|---------|
| [SQLite.swift](https://github.com/stephencelis/SQLite.swift) | 0.15+ | MIT | Type-safe SQLite wrapper |

No other external dependencies. All other functionality uses Apple frameworks:
- **SwiftUI** — UI
- **AppKit** — Menu bar, window management
- **Carbon** — Global hotkey registration
- **CoreGraphics** — Paste simulation (CGEvent)
- **ServiceManagement** — Launch at login

---

## 🛡️ Privacy & Security

- **No network access** — CopyBrain never sends data anywhere
- **Local storage only** — All data stored in `~/Library/Application Support/CopyBrain/`
- **Configurable privacy** — Ignore apps and content patterns
- **No image storage** — Only plain text and URLs are recorded (binary/image types are safely ignored)
- **iCloud sync** — Storage layer is protocol-based and ready for future iCloud sync (stubbed)

---

## 🗺️ Roadmap

- [x] Quick Shortcuts (⌘1-9)
- [x] PKG installer
- [ ] Image clipboard support
- [ ] iCloud sync across devices
- [x] Custom global hotkey configuration (Preferences → General → Shortcut)
- [ ] Rich text support
- [ ] Clipboard history export/import
- [ ] Spotlight integration

---

## 📄 License

MIT License — See [LICENSE](LICENSE) for details.

© 2026 - Avinash Bhat

---

<p align="center">
  <b>CopyBrain</b> — Built by <b>Avinash Bhat</b><br>
  <i>Your clipboard, secured and supercharged.</i><br>
  <small>© 2026 - Avinash Bhat</small>
</p>
