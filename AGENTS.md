# Working on Propositi

Propositi is a native SwiftUI app for macOS 14 and later. It uses Swift Package Manager and the system SQLite library.

## Pull requests

Every change to `main`, including documentation, goes through a pull request. Follow the branch naming, commit and PR title formats, and draft-to-review workflow in [CONTRIBUTING.md](CONTRIBUTING.md).

## Where to make changes

- `Sources/Propositi/` contains the weekly grid, habit editor, stats, menu bar, settings, and shared UI store. The main window and menu bar share one `Store`. Use its update methods so a check-in saves and replans reminders from either surface.
- `Sources/PropositiCore/` owns civil dates, recurrence, historical rules, streaks, SQLite persistence, and reminder planning. Use `Habit.due(on:)` for scheduled occurrences and `Tracker.score` for completion totals.
- `Tests/PropositiTests/` exercises the core rules and storage. Use a temporary database for persistence tests. Production data lives outside the checkout.

## Behavior to preserve

Weeks start on Monday. A repeat interval is anchored to the week containing the habit’s start date. Apply schedule edits as dated revisions so past check-ins keep their original meaning. An unfinished current day keeps yesterday’s streak alive until the day ends.

## Build and verify

When another input exercises a behavior already covered by a table-driven test, add a case to that table. For example, add a weekday mask to `dailyWeekdaysAndWeekends()` for another weekly schedule. Use a separate top-level test for a distinct behavior.

Run `swift test` from the repository root. For changes to the UI, menu bar, or notifications, run `./Scripts/build-app.sh` and open `dist/Propositi.app` to exercise the packaged app. The script uses `Resources/Info.plist` and the app icon when assembling the bundle.
