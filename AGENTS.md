# Planid

Personal planning app in Flutter for **macOS and Android** (iOS kept possible).
Offline-first, single user, no login. One set of items shown primarily as
**Tree, Board, Calendar** (plus **Today** and **Recent**). An idea, goal,
step or task is the same object with a different type label.

**IN V1:** local due-date reminders (`ReminderService` via
`flutter_local_notifications`).
**NOT IN V1:** AI, sync, accounts.

## Data model (drift / SQLite)

`Node`: id (text UUID), parentId (nullable), title, notes,
type (idea|goal|step|task), status (todo|inProgress|done), dueDate (nullable),
sortOrder, createdAt, updatedAt.

- Unlimited nesting; never allow moving a node into its own descendants.
- Parent progress = done leaf descendants / all leaf descendants (shown as "3/5").
- Deleting a parent asks for confirmation and offers Undo
  (snapshot removed rows in memory, Undo re-inserts with original ids).

## State

Riverpod (v3). All views update live from the database via drift `watch()`
streams exposed as providers.

## Screens

1. **Today** (home): overdue, due today, in progress, **Inbox** (undated root
   items with status todo), and a quick-capture field.
   Quick capture creates an item with **no due date** (it lands in Inbox).
2. **Tree**: collapsible indented list; drag to reorder or re-parent;
   progress "3/5" on parents.
3. **Board**: To do / In progress / Done, drag and drop, **leaf items only**,
   each card shows its parent's name. On phones, swipe between columns.
4. **Calendar**: table_calendar, month and week; tap a day to see or add items.
5. **Recent**: all items newest-change first (`Cmd+5`).
6. **Detail**: side panel on desktop, bottom sheet on phone.

## Design (quiet paper notebook)

Lots of whitespace, few colors, no gradients.

| Token | Light | Dark |
|---|---|---|
| background | #FAF9F5 | #262624 |
| surface | #FFFFFF | #30302E |
| text | #1F1E1D | #F5F4EF |
| muted | #6B6A63 | #A6A49B |
| border | #E8E6DC | #44433F |
| accent (terracotta) | #C6613F | #D97757 |

- Accent **only** for primary actions, today, and progress (plus `sage` #6F8F6A
  for done and `deepRed` #B3423A with a dark-mode variant for overdue/error).
- Fonts (bundled in `assets/fonts/`): Lora for headings, Inter for
  everything else. Scale: 28 / 20 / 15 / 13.
- Radius 12 for cards, 8 for buttons, 1px borders, almost no shadows.
- Spacing: multiples of 4; content max width 860.
- Motion: 150–200 ms ease-out; respect reduced motion
  (`core/motion.dart` collapses durations when `MediaQuery.disableAnimations`).
- Navigation: sidebar on wide screens (≥ 900 px), bottom bar on narrow ones.
- Empty states: one friendly sentence and one button.
- Do not copy Claude's logo or brand assets.

## Quality bar

- Desktop shortcuts: Cmd+N new item, Cmd+1–5 switch screens.
  Enter adds a sibling, Tab / Shift+Tab indents or outdents — **only when the
  tree has focus and no text field is being edited**.
- Keep UI (`lib/ui`), data (`lib/data`) and logic (`lib/logic`) strictly
  separated. Shared foundations in `lib/core`.
- Unit tests for progress and tree moves; run `flutter test` after each step.

## Tree drag & drop — decisions

- Tree drag: use **LongPressDraggable on touch** so vertical scrolling still
  works, and a **normal Draggable with a mouse**.
- **Build drag and drop as its own sub-step**, after the tree and keyboard
  moves already work.

## Technical decisions

- **drift ^2.36.0** with the `sqlite3` 3.x build hooks — **no
  `sqlite3_flutter_libs`** (sqlite3 3.x bundles SQLite itself; drift 2.32+
  is built on sqlite3 3.x).
- **two_dimensional_scrollables TreeView** for the tree (flutter.dev,
  maintained). It has **no built-in drag & drop** — drag reorder/re-parent is
  custom: drop above/below a row = reorder among siblings, drop on a row =
  re-parent as child, hover-to-expand timer, descendant guard on drop.
- Descendant guard is a pure function in `logic/tree_ops.dart`, unit tested,
  re-enforced in the repository.
- Board DnD uses Flutter's native Draggable/DragTarget (no extra package).
- Fonts are static TTFs from official GitHub releases
  (Lora and Inter v4.1) — both OFL.

## Build order & status

1. [x] Theme + fonts + shell skeleton (tokens, ThemeData, sidebar/bottom-bar
       shell, motion, layout helpers, placeholder screens with empty states).
2. [x] Data: drift schema, DAO, repository, providers, `build_runner`,
       unit tests (progress, tree ops, repository).
3. [x] Tree (List + Diagram baseline): TreeView list with drag & drop,
       keyboard moves (Enter / Tab / Shift+Tab with focus rules), Detail panel
       (side panel + bottom sheet), delete/undo, pan/zoom diagram with progress
       colors and node action bar.
4. [x] Board.
5. [x] Calendar.
6. [x] Today + Recent + Reminders (quick capture, sections incl. Inbox,
       Recent screen, local due-date notifications, Lora headings, theme toggle).
7. [ ] Tree diagram drag & drop (reorder, re-parent, drop indicators, Undo) +
       remaining screen & design polish.

## Known issues / notes for review

- Widget tests unmount the app via `unmountApp(tester, db)` helpers so drift's
  deferred stream-close timers drain before the fake-async timer check.
- Synthetic flings (`tester.drag`) can stall a PageView's settle in fake
  async — the phone-board test drives the PageController directly instead.
  A real-device swipe check is on the manual test list.

## Commands

```sh
flutter run -d macos          # run the app
flutter test                  # unit + widget tests
dart run build_runner build --delete-conflicting-outputs   # drift codegen (step 2+)
```

## Conventions

- Colors: read via `context.colors` (`ThemeExtension<AppColors>` in
  `core/theme/app_colors.dart`) — never hardcode hex outside that file.
- Type: use the theme's `TextTheme` roles (28 = headlineSmall, 20 = titleLarge,
  15 = body, 13 = label/small).
- Spacing/radius/width constants: `core/layout.dart`.
- Durations/curves: `core/motion.dart` (`Motion.of(context)` for
  reduced-motion-aware durations).
- Screen switching state lives in `logic/providers.dart`
  (`screenIndexProvider`); data providers join that file in step 2.
