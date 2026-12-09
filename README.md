# PomodoroMac

Native macOS Pomodoro timer app built with SwiftUI, Swift Charts, and Swift Package Manager (`macOS 14+`).

## Features

- **Customizable Timer & Breaks**: Configure Focus (`1–180 min`), Short Break (`1–60 min`), Long Break (`1–90 min`), sessions before long break (`1–12`), or apply presets (`Classic 25/5/15`, `Deep Work 50/10/20`, `Sprint 15/3/10`).
- **Menu Bar & Main Window**: Live countdown in the macOS menu bar with quick Start/Pause, Reset, Finish & Log, and Skip controls.
- **Daily Work Tracking**: Tracks hours worked today against a customizable daily goal, logs sessions automatically on completion (or via **Finish & Log** / manual `+ Log`), and persists history to `~/Library/Application Support/PomodoroMac/`.
- **Weekly Analysis**: Interactive 7-day bar chart (with daily goal line), week-over-week comparison, daily average, most productive day, active & goal streaks, peak focus hours chart, and work-by-label breakdown.

## Launch the App

Open the prebuilt app bundle:

```bash
open build/Pomodoro.app
```

Or rebuild the `.app` bundle from source:

```bash
./scripts/bundle_app.sh
```

## Run Tests

```bash
swift test
```
