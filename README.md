# DO

A minimal glass to-do app for iOS 26+, built around a Lock Screen / Dynamic Island Live Activity.

## Run it

1. Open `DO.xcodeproj` in Xcode 27.
2. Simulator: press Run. No changes needed.
3. Device: in `Config/Base.xcconfig`, set `DO_BUNDLE_PREFIX` and `DO_APP_GROUP` to identifiers you own. Pick your Team on both targets, and register the App Group in your developer account.

## Layout

| Folder | Target | What's in it |
| --- | --- | --- |
| `DO/` | App | SwiftUI screens, SwiftData model, repository, Live Activity manager, App Intents |
| `Shared/` | App + widget | Appearance model, `ActivityAttributes`, Live Activity views, `ToggleTaskIntent` |
| `DOWidgets/` | Widget extension | `ActivityConfiguration` + Dynamic Island |
| `Config/` | — | xcconfig, Info.plists, entitlements |

The project uses folder-synced groups, so new files dropped into these folders are picked up automatically.

## How it fits together

- `TaskRepository` is the only place tasks change. Every write saves, reschedules reminders and refreshes the Live Activity, whether it comes from the app, Siri/Shortcuts or a Lock Screen tap.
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
