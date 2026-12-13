# DO

A minimal black-and-white to-do and habit tracker for iOS 26+, built around a Lock Screen / Dynamic Island Live Activity.

<p align="center">
  <img src="docs/screenshots/tasks-light.png" width="240" alt="Tasks in Light Mode">
  <img src="docs/screenshots/habits-light.png" width="240" alt="Habits in Light Mode">
  <img src="docs/screenshots/tasks-dark.png" width="240" alt="Tasks in Dark Mode">
</p>

<p align="center">
  <img src="docs/screenshots/habits-dark.png" width="240" alt="Habits in Dark Mode">
  <img src="docs/screenshots/studio-dark.png" width="240" alt="Studio, where the Live Activity is styled">
  <img src="docs/screenshots/widget-habit.png" width="240" alt="Large Habit widget on the Home Screen">
</p>

## Features

- **Tasks** with due dates, reminders, and Remaining / Completed / Deleted views.
- **Habits** with a weekday schedule, streaks and a week strip you tap to check in.
- **Categories** shared by tasks and habits. Filter by one, or group the list by category.
- **Live Activity** on the Lock Screen and in the Dynamic Island. Tick tasks off without unlocking, and style it in **Studio** (background, glass, font, accent).
- **Home Screen widgets** in every size:
  - **To Do:** all tasks or one category. Tap a circle to complete a task.
  - **Habit:** one habit over a week, month or year, as a GitHub-style grid. Edit the widget to pick the category, habit and range.
- **Lock Screen widgets:** the To Do and Habit widgets also come in circular, rectangular and inline sizes.
- **Siri & Shortcuts:** add tasks, complete the next task, and more, with an optional category.
- **Black and white:** the app follows Light or Dark Mode. Only your categories and habits carry color.

## Run it

1. Open `DO.xcodeproj` in Xcode 27.
2. Simulator: press Run. No changes needed.
3. Device: in `Config/Base.xcconfig`, set `DO_BUNDLE_PREFIX` and `DO_APP_GROUP` to identifiers you own. Pick your Team on both targets, and register the App Group in your developer account.

## Layout

| Folder | Target | What's in it |
| --- | --- | --- |
| `DO/` | App | SwiftUI screens, SwiftData models, repositories, Live Activity manager, App Intents |
| `Shared/` | App + widget | Appearance model, `ActivityAttributes`, Live Activity views, widget snapshot, widget settings intents, `ToggleTaskIntent` |
| `DOWidgets/` | Widget extension | Live Activity + Dynamic Island, To Do and Habit widgets (Home Screen and Lock Screen) |
| `Config/` | — | xcconfig, Info.plists, entitlements |
| `docs/` | — | README screenshots |

The project uses folder-synced groups, so new files dropped into these folders are picked up automatically.

## How it fits together

- `TaskRepository` is the only place tasks change. Every write saves, reschedules reminders and refreshes the Live Activity, whether it comes from the app, Siri/Shortcuts or a Lock Screen tap.
- Widgets don't open the database. After each change the app writes a small JSON snapshot (`WidgetSnapshot`) to the App Group and reloads the widgets, which read only that file.
- The Lock Screen view (`Shared/LiveActivityUI/LockScreenActivityView.swift`) is also what the Studio preview renders, so the preview matches the Lock Screen.
- Appearance travels inside the activity's content state (well under ActivityKit's 4 KB limit), so applied changes show up immediately.

## Live Activity limits DO works within

- **Height:** the Lock Screen presentation is capped at 160 pt. DO shows as many rows as fit for the chosen density and font size, and the Studio says how many.
- **No text input in Live Activities:** the **+** button deep-links to Quick Add.
- **Dynamic Island background:** always system black. Only the accent color, font and checkbox style carry over.
- **No live blur:** Live Activities can't blur what's behind them. Photo blur is baked into the image, and glass "frost" is a diffusion layer.
- **Lifetime:** iOS ends Live Activities after about 8 hours. With auto-start on, DO starts a new one when you open the app.

## Action Button & Back Tap

Apps can't take over either one directly. DO provides App Intents (**Add Task**, **Quick Add in DO**, **Complete Next Task**, **Complete Task**, **Get Pending Tasks**, **Show/Hide on Lock Screen**) that you assign:

- **Action Button:** Settings → Action Button → Shortcut → DO → Add Task
- **Back Tap:** make a Shortcut with DO's Add Task action, then Settings → Accessibility → Touch → Back Tap → Double/Triple Tap → that Shortcut
