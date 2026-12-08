# Propositi

A local-first Mac habit tracker. Check off habits in a weekly grid or from the menu bar, then open **Stats** to see your streaks and a year of daily completions.

![Schedule piano practice for Tuesdays and Thursdays, check off Thursday in the weekly grid, and see a four-day streak in Stats.](docs/images/propositi-walkthrough.gif)

## Clone and run

You’ll need macOS 14 or later and Swift 6.1 or later. Check with `swift --version`. If the developer tools are missing, run `xcode-select --install` and finish the installer. A private clone requires a GitHub account with access.

Run these commands in Terminal.

```sh
git clone https://github.com/alexcaldarone/habit-tracker.git
cd habit-tracker
./Scripts/build-app.sh
open dist/Propositi.app
```

The script builds and locally signs the app for your Mac.

## Install in Applications and keep in Dock

1. Quit Propositi with **⌘Q**. From the checkout, run `open dist` to reveal the bundle in Finder.
2. Drag **Propositi.app** into **Applications** and open that copy. You can now find it in Launchpad on macOS 14–15 or in Spotlight’s Apps view on newer macOS versions.
3. Control-click its Dock icon and choose **Options → Keep in Dock**.

## Everyday use

- **New habit** (**⌘N**) sets the daypart, skill, weekdays, repeat interval, and optional end date. For alternate Tuesdays and Thursdays, choose **Twice a week**, select **Tue** and **Thu**, and set **Repeat every 2 weeks**. The preview shows the next three dates.
- **Week** lets you check off today or correct a past day. Use a row’s menu to edit, reorder, or archive the habit. The overall streak advances when every scheduled habit in a day is complete. Unscheduled days are skipped.
- **Reminders** are under the bell. Choose a time for each daypart and allow macOS notifications. Propositi schedules unfinished habits up to 21 days ahead and refreshes the schedule while running. Closing the window keeps the menu bar checklist available.
- **Backups** are under **Settings → Export backup / Restore backup**. Your local database lives at `~/Library/Application Support/Propositi/tracker.sqlite`.

To work on the source, open `Package.swift` in Xcode and run `swift test` from the checkout.
