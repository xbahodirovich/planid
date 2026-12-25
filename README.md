<div align="center">

<img src="docs/icon-readme.png" width="140" alt="Planid icon">

# Planid

### *Plan the idea.*

**Every big idea starts small. Grow it into goals, break it into tasks, and watch it bloom.**

![Flutter](https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white)
![Platform](https://img.shields.io/badge/macOS-supported-C6613F?logo=apple&logoColor=white)
![Offline](https://img.shields.io/badge/offline-first-6F8F6A)

[Why](#-why-planid) · [Features](#-five-ways-to-see-your-plan) · [Start](#-getting-started) · [Roadmap](#-roadmap)

</div>

---

## 💡 Why Planid?

Ideas are easy to write down and hard to finish. Planid connects the two: one idea becomes a tree of small steps you can actually do.

```mermaid
flowchart LR
    A([💡 Launch my app]) --> B([Design])
    A --> C([Build])
    A --> D([Share])
    B --> B1([Pick colors]):::done
    B --> B2([Draw screens]):::doing
    C --> C1([Data layer]):::done
    C --> C2([Tree view]):::doing
    D --> D1([Write README]):::todo

    classDef done fill:#6F8F6A,color:#fff,stroke:none
    classDef doing fill:#C6613F,color:#fff,stroke:none
    classDef todo fill:#E8E6DC,color:#1F1E1D,stroke:none
```

<div align="center"><sub>🟢 done &nbsp; 🟠 in progress &nbsp; ⚪ not started</sub></div>

## ✨ Five ways to see your plan

| | View | What it gives you |
|---|---|---|
| ☀️ | **Today** | Quick capture, overdue, due today, in progress and Inbox |
| 🌳 | **Tree** | List or zoomable diagram with drag and drop and progress colors |
| 📋 | **Board** | To do → In progress → Done |
| 📅 | **Calendar** | Due dates by month or week |
| 🕘 | **Recent** | Your latest changes first |

Plus 🔔 local reminders at 09:00, 🌗 light and dark themes, and ↩️ Undo for moves and deletes.

## 🔒 Your ideas stay yours

No account. No login. Everything is stored on your device.

## 🚀 Getting started

You need Flutter 3.47 or newer. macOS builds also need Xcode.

```bash
git clone https://github.com/<your-username>/planid.git
cd planid
flutter pub get
dart run build_runner build
flutter run -d macos
```

Check and build:

```bash
flutter analyze
flutter test
flutter build macos --release
```

> 🤖 Android support is in progress. iOS is not tested yet.

## ⌨️ Shortcuts

| Keys | Action |
|---|---|
| <kbd>⌘</kbd> <kbd>N</kbd> | New item |
| <kbd>⌘</kbd> <kbd>1</kbd> – <kbd>5</kbd> | Switch screens |
| <kbd>Enter</kbd> | Add a sibling in the tree |
| <kbd>Tab</kbd> / <kbd>⇧</kbd> <kbd>Tab</kbd> | Indent / outdent |

## 🧱 Under the hood

**Flutter · Riverpod · drift (SQLite) · table_calendar**

<details>
<summary>Project structure</summary>

```text
lib/
  core/    theme, layout, motion, shortcuts
  data/    database, model, repository
  logic/   progress, tree operations, layout, providers
  ui/      shell, screens, shared widgets
```

</details>

## 🗺️ Roadmap

- [ ] Backup and restore
- [ ] Search
- [ ] Filter by goal
- [ ] Repeating tasks
- [ ] Uzbek and Russian interface

---

<div align="center">

Fonts: [Lora](https://github.com/cyrealtype/Lora-Cyrillic) and [Inter](https://github.com/rsms/inter) (SIL Open Font License)

<img src="docs/icon-readme.png" width="48" alt="">

**Plant an idea today.**

</div>
