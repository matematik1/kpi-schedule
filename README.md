# KPI Schedule

A class schedule app for students of Igor Sikorsky Kyiv Polytechnic Institute (KPI), for **Windows 11** and **Android**. It is not an official KPI product.

[Website](https://matematik1.github.io/kpi-schedule/) · [Українською](README.uk.md) · License: [MIT](LICENSE)

## Install

**Windows 11:** download `KpiSchedule-Setup.exe` from the [latest release](https://github.com/matematik1/kpi-schedule/releases/latest). The small installer checks GitHub for the newest version, shows the license, installs to `%LOCALAPPDATA%\Programs\KPI Schedule` (no administrator rights) and asks before updating. It is available in Ukrainian and English (toggle in the title bar) with light and dark themes. Run it again to update; uninstall from Windows Settings.

**Android:** download `kpi-schedule-android.apk` from the same page and allow installing from this source.

## Features

- Loads the schedule of your group from [schedule.kpi.ua](https://schedule.kpi.ua) and keeps an offline copy. The default group is IP-o51 (`groupId=5835`); change it in Settings.
- Detects the current week (1st or 2nd) automatically. You can correct it manually.
- Highlights the current and the next class, with progress of the current one.
- Per-subject Zoom, Google Meet or Telegram links: one shared link, or separate ones for lectures and for practicals/labs. Class cards get a **Join** button.
- Notifications N minutes before a class (5, 10, 15 or 30) and at its start, with **Join** and **Remind in 5 min** actions.
- No class reminders during the exam session and holidays, following the official [KPI academic calendar](https://osvita.kpi.ua/grafik). Can be turned off in Settings.
- New Year theme with snow and a garland: automatic from December 1 to January 14, or always on/off.
- All timing uses the Europe/Kyiv time zone, so reminders are correct wherever you are. Local time can be shown next to it.
- Ukrainian (default) and English interface.
- Native look: Fluent Design with Mica on Windows, Material 3 with dynamic colors on Android.

## Background behavior

- **Android:** reminders are scheduled with `AlarmManager` for the next 28 days and survive reboots. On Xiaomi/HyperOS also allow *Autostart* and set battery to *No restrictions* for the app.
- **Windows:** reminders are scheduled toasts delivered by the OS even when the app is closed. An optional *Launch with Windows* toggle (off by default) refreshes the schedule silently at sign-in.

## Build from source

Requirements: [Flutter](https://docs.flutter.dev/get-started/install) 3.50+, Visual Studio 2022+ with *Desktop development with C++* (Windows), Android Studio with API 37 and NDK 28.2.13676358 (Android), `nuget.exe` on PATH, Windows Developer Mode.

```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1   # first run: generates platform folders
flutter run -d windows
flutter run -d <android-device-id>
flutter test
```

Release builds:

```powershell
flutter build windows --release
flutter build apk --release
```

Notes:

- Build from a path with **ASCII characters only**; the Android Gradle plugin and the Windows AOT compiler fail on Cyrillic paths.
- The schedule site only serves real browsers, so the app loads it in a hidden WebView (WebView2 on Windows, `webview_flutter` on Android) and parses the embedded Next.js data. Group list comes from `https://cdn.cloud.kpi.ua/schedule-groups-ukrainian.json`.
- More details (in Ukrainian): [README.uk.md](README.uk.md).

## Updating the academic calendar

Session and holiday dates live in `lib/core/academic_calendar.dart` (currently 2026/2027, full-time). Add the next year's dates there once KPI approves them. Spring dates match bachelor years 1-3; year 4 and some specialties differ.

## Project structure

```
lib/
  main.dart                    entry point, splash, headless autostart mode
  app/app_controller.dart      state: schedule, weeks, current/next class
  core/                        Kyiv time, academic calendar, UA/EN strings
  data/                        schedule loader, models, settings
  services/                    notifications, Windows integration
  ui/festive.dart              New Year theme: snow and garland
  ui/android/                  Material 3
  ui/windows/                  Fluent UI
tools/make_icons.py            generates icons from one logo
docs/                          website (GitHub Pages)
```

## Building the installer

The Windows installer is a small custom WPF program (about 150 KB), written in C# and compiled with the compiler that ships with Windows. No Visual Studio, Inno Setup or other tools are needed.

| File | Purpose |
| --- | --- |
| `installer/Setup.cs` | Installer and uninstaller UI and logic |
| `installer/app.manifest` | Per-user execution level (no administrator prompt) |
| `installer/build.ps1` | Build script |

Build:

```powershell
powershell -ExecutionPolicy Bypass -File installer\build.ps1
```

The result is `dist\KpiSchedule-Setup.exe`. Requirements: Windows 10/11 with .NET Framework 4.8 (included in Windows) and `LICENSE` and `windows\runner\resources\app_icon.ico` in the repository.

How it works:

- On start it queries the latest GitHub release and downloads the `*windows-x64.zip` asset, so one installer always installs the newest version. To ship an update, publish a new release with such an asset. Pack it with `tools/package.ps1`.
- It installs to `%LOCALAPPDATA%\Programs\KPI Schedule`, creates Start menu and optional desktop shortcuts, and registers the app in Windows "Installed apps".
- Running it again offers an update or reinstall. The copy saved as `uninstall.exe` in the app folder removes the app, shortcuts and registry entries (settings can be kept).
- The repository name is set by the `Repo` constant in `Setup.cs`; change it if you fork the project.

## License

[MIT](LICENSE)
