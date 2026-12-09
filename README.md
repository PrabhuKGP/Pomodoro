# PomodoroMac

Native macOS Pomodoro timer app built with SwiftUI, Swift Charts, and Swift Package Manager (`macOS 14+`).

## Features

- **Customizable Timer & Breaks**: Configure Focus (`1–180 min`), Short Break (`1–60 min`), Long Break (`1–90 min`), sessions before long break (`1–12`), or apply presets (`Classic 25/5/15`, `Deep Work 50/10/20`, `Sprint 15/3/10`).
- **Menu Bar & Main Window**: Live countdown in the macOS menu bar with quick Start/Pause, Reset, Finish & Log, and Skip controls. Closing the main window keeps the timer running in the menu bar.
- **Daily Work Tracking**: Tracks hours worked today against a customizable daily goal, logs sessions automatically on completion (or via **Finish & Log** / manual `+ Log`), and persists history locally to `~/Library/Application Support/PomodoroMac/`.
- **Weekly Analysis**: Interactive 7-day bar chart (with daily goal line), week-over-week comparison, daily average, most productive day, active & goal streaks, peak focus hours chart, and work-by-label breakdown.

## Install from GitHub Releases

1. Download the latest `Pomodoro-macOS.zip` from the [Releases](https://github.com/PrabhuKGP/Pomodoro/releases) page.
2. Unzip it and move `Pomodoro.app` into `/Applications`.
3. **First launch (macOS Gatekeeper):** Because open-source releases are ad-hoc signed without an Apple Developer ID certificate, macOS may block the first launch. Either:
   - Right-click `Pomodoro.app` → **Open** (or go to **System Settings → Privacy & Security → Open Anyway**), **or**
   - Remove the quarantine attribute in Terminal:
     ```bash
     xattr -cr /Applications/Pomodoro.app
     ```

## Build from Source

Requires **macOS 14+** and **Swift 6.1+** (Xcode or Xcode Command Line Tools).

```bash
git clone https://github.com/PrabhuKGP/Pomodoro.git
cd Pomodoro
./scripts/bundle_app.sh
open build/Pomodoro.app
```

*(If running inside a restricted environment where SwiftPM's sandbox fails, pass `./scripts/bundle_app.sh --disable-sandbox`.)*

## Quitting the App

Closing the window keeps the timer active in the menu bar. To quit completely:

- Click the timer/icon in the macOS menu bar → **Quit**, or
- Press **`⌘Q`** while the Pomodoro window is focused.

## Creating a Release Archive (Maintainers)

Build the `.app` bundle and package it into a zip archive for GitHub Releases:

```bash
./scripts/bundle_app.sh
ditto -c -k --keepParent build/Pomodoro.app build/Pomodoro-macOS.zip
```

Then upload `build/Pomodoro-macOS.zip` to a new tag on **GitHub → Releases**.

## Run Tests

```bash
swift test
```
