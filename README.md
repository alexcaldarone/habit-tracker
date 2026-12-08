# Propositi

A local-first Mac habit tracker. Check off habits in a weekly grid or from the menu bar, then open **Stats** to see your streaks and a year of daily completions.

![Schedule piano practice for Tuesdays and Thursdays, check off Thursday in the weekly grid, and see a four-day streak in Stats.](docs/images/propositi-walkthrough.gif)

## Install on your Mac

You’ll need macOS 14+ and Swift 6.1+. If the developer tools are missing, run `xcode-select --install`. In Terminal, clone the project once and install it.

```sh
git clone https://github.com/alexcaldarone/habit-tracker.git
cd habit-tracker
./Scripts/update-app.sh
```

**After a merge**, save any open habit draft, quit Propositi with **⌘Q**, and run `./Scripts/update-app.sh` again from the checkout. If your clone predates the script, first run `git pull --ff-only` on `main`. The updater builds the latest `main` from `origin` in a temporary folder, replaces `/Applications/Propositi.app`, and opens it. Your habits stay in Application Support. To pin this copy, Control-click its Dock icon and choose **Options → Keep in Dock**.

**Download an Apple silicon build.** Sign in to GitHub, open the latest successful [main build](https://github.com/alexcaldarone/habit-tracker/actions/workflows/tests.yml?query=branch%3Amain+event%3Apush), and download `Propositi-apple-silicon.zip` under **Artifacts**. Quit Propositi, unzip the download, and drag the app into Applications. These builds are ad-hoc signed and macOS may block a downloaded copy. The local install command above also works on Intel Macs.

## Everyday use

- **New habit** (**⌘N**) sets the daypart, skill, weekdays, repeat interval, and optional end date. For alternate Tuesdays and Thursdays, choose **Twice a week**, select **Tue** and **Thu**, and set **Repeat every 2 weeks**. The preview shows the next three dates.
- **Week** lets you check off today or correct a past day. Use a row’s menu to edit, reorder, or archive the habit. The overall streak advances when every scheduled habit in a day is complete. Unscheduled days are skipped.
- **Reminders** are under the bell. Choose a time for each daypart and allow macOS notifications. Propositi schedules unfinished habits up to 21 days ahead and refreshes the schedule while running. Closing the window keeps the menu bar checklist available.
- **Backups** are under **Settings → Export backup / Restore backup**. Your local database lives at `~/Library/Application Support/Propositi/tracker.sqlite`.

To work on your current branch, run `swift test` and `./Scripts/build-app.sh` from the checkout. The development build is in `dist/Propositi.app`.
