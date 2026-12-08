# Propositi

A native macOS habit tracker with a Monday–Sunday spreadsheet, a menu bar checklist, local reminders, and a GitHub-style completion calendar. Habits and check-ins stay on your Mac.

## Run the app

Requires macOS 14 or later. To build from source, install Apple's Swift 6.1 or later toolchain (Xcode or the Command Line Tools) and run these commands from the checkout.

```sh
./Scripts/build-app.sh
open dist/Propositi.app
```

The script builds for the current Mac's architecture and ad-hoc signs a personal-use application bundle. Open the bundle to use menu bar integration and notifications. You can move it to Applications. Open `Package.swift` in Xcode to edit the source. Run `swift test` for the recurrence, history, storage, and reminder tests.

## Plan your week

Choose **New habit** or press **⌘N**. Give the habit a name, a time of day, and an optional skill. Select its start date and, optionally, its last scheduled date. The preview shows the next three occurrences.

| Frequency | Days |
| --- | --- |
| Every day | All seven |
| Weekdays or weekends | Monday–Friday or Saturday–Sunday |
| Twice a week | Any two weekdays you choose |
| Custom days | Any nonempty selection |

The repeat interval ranges from one to twelve weeks. For example, select **Twice a week**, **Tuesday** and **Thursday**, then set **Repeat every 2 weeks**. The first active week is the Monday-based week containing the start date. Starting on a Wednesday makes Thursday the first check. The following week is skipped.

Use the row menu to edit, reorder, or archive. **Manage habits** in the window header includes habits scheduled to start in a future week. Edits apply from today, including to today's eligible check, and preserve earlier weeks. Archiving keeps earlier history and any check already recorded today.

## Check in

Click a checkbox in the weekly grid or in the menu bar popover. Use the arrow keys on a focused grid checkbox to move to another eligible cell, and Space to toggle it. Past days remain editable. A dash means that the habit was unscheduled. Future checkboxes unlock on their local calendar day.

The menu bar popover offers today's checklist, the current streak, a four-week activity calendar, and the same habit editor as the main window. Closing the main window keeps the menu bar control available while Propositi is running.

**Stats** shows weekly adherence through today, the number of habits fully kept, current and best streaks per habit and skill, and the past 365 days. Select an activity square to open its week. Every scheduled check must be complete for a perfect day. An unfinished today gives you until the end of the day to continue yesterday's streak. Days with no scheduled habits are skipped. Per-skill calculations use skill membership on each historical date.

## Reminders

Open the bell in the main window, or **Propositi → Settings**. Enable morning, afternoon, or evening reminders separately and choose a local time for each. macOS requests notification permission when you first enable one.

Propositi groups unfinished habits into one notification per daypart. Checking off the last outstanding habit removes that pending reminder. Clicking a notification opens the current week. The app schedules up to 21 days ahead and refreshes the pending requests when you use the app, change habits or preferences, or cross into a new day. Scheduled reminders can arrive while the app is closed. Reopen the app to replenish them after an extended absence. Delivery also follows macOS notification and Focus settings.

## Data and backup

The local SQLite database is stored at `~/Library/Application Support/Propositi/tracker.sqlite`. Each change commits in a transaction. Habit revisions preserve historical schedules. A habit and civil date uniquely identify a check-in. Both windows use the same in-memory state and database connection.

Use **Settings → Export backup** for a portable, versioned JSON file. **Restore backup** validates it and asks before replacing local data. It includes habit order, schedule history, check-ins, and reminder settings. macOS manages permission to show notifications separately.
