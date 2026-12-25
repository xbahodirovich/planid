<h1 align="left">
  <img src="icon.png" width="44" alt="Planid icon" /> Planid
</h1>

A quiet personal planning app for **macOS and Android** (iOS kept possible).
Offline-first, single user, no login — one set of items, shown many ways.

An idea, goal, step, or task is the **same object** with a different type
label, so every view always agrees.

## Views

- **Today** — quick capture, Overdue, Due today, In progress, Inbox.
- **Tree** — collapsible list *and* a pan/zoom diagram (branches right, or
  subtasks below with the orientation toggle). Drag to reorder or re-parent,
  keyboard moves (`Enter`, `Tab`/`Shift+Tab`), delete with Undo.
- **Board** — To do / In progress / Done, drag between columns, leaf items
  only, swipeable on phones.
- **Calendar** — month/week, tap a day to see or add items.
- **Recent** — everything, newest change first.

## Extras

- Local due-date reminders at 09:00 on the due day
  (`flutter_local_notifications`).
- Parent progress from leaf descendants (`3/5`), colored status everywhere.
- Light/dark “quiet paper notebook” theme, persisted.
- Desktop shortcuts: `Cmd+N` new item, `Cmd+1…5` switch screens.

## Development

```sh
flutter run -d macos        # or -d <android device>
flutter test                # unit + widget tests
dart run build_runner build --delete-conflicting-outputs   # drift codegen
dart run flutter_launcher_icons          # regenerate icons from icon.png
```

Stack: Flutter, Riverpod 3, drift (SQLite), table_calendar,
two_dimensional_scrollables. Fonts: Lora (headings) and Inter — both OFL.
