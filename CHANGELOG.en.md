## v9.13.10 - Native Engine 3.0 Beta Setup (experimental)
- Isolates Beta installation identity, shortcuts, mutex and data folders.
- Temporarily blocks stable updates from Beta pending a separate update channel.
- CI uploads Setup and SHA256 after compilation, installation and removal tests. Interactive tests remain pending. Main unchanged.

## v9.13.10 - Native Engine 3.0 (experimental branch)
- C# prototype hosting Windows PowerShell 5.1 in CW-WinOptimizer.exe with an STA runspace.
- Installed update restart uses the native host with restricted staged filenames and Git blob integrity. Portable path retained.
- Isolated CI checks; full interactive startup and update tests pending. Not published to main.

## v9.13.10 - Taskbar Icon Fix (2026-12-14)
- Distinct transparent ICO resource for installed shortcuts and window; native large and small window icon assignment.
- Fixes Icon Clarity C# compilation error. New Setup required; interactive taskbar testing pending.
- Commit: 75b90a2b34a02029872274ae1e081e9c0381e149

## v9.13.10 - Setup Icon Clarity (2026-12-14)
- Regenerates icons from the highest-resolution source with proportional bicubic scaling and chroma transparency; preserves gold contrast on light and dark surfaces.
- Adds previews of all seven sizes. No engine changes. Interactive language selector testing pending.
- Commit: 9a03cbf0eed721c7f068203bc9af557cdb7a587d

## v9.13.10 - Window visual identity (2026-12-14)
- Installs and uses the transparent multi-size ICO for login, main window and taskbar instead of the old ProgramData resource.
- Simplifies title to CW-WinOptimizer | FREE or PRO. New Setup required for the ICO; portable retains previous icon. Interactive desktop testing pending.
- Commit: c262914c7c16c3aca1c9677c9939a1d784f27286

## v9.13.10 - Setup IconFix (2026-12-14)
- Small 32-bit DIB icons with transparency masks, 256px PNG, and validation of extracted Setup and launcher icons on white backgrounds.
- Distinct CW-WinOptimizer-Setup-IconFix.exe filename. No engine changes.
- Commit: 0824c0d37f70e006d2ee95ab052ba6d6da2bdcad

## v9.13.10 - Transparent installer icon (2026-12-14)
- Generates a gold ICO with alpha transparency at all original sizes for Setup and launcher; validates transparent corners and visible content.
- Preserves engine, preferences and updates. Interactive language selector testing pending.
- Commit: 4e8b80c3cdedc21264036317550611f522891b29

## v9.13.10 - CW Native Launcher 2.0 (2026-12-14)
- Shares CWTech.CWWinOptimizer taskbar identity across installed engine, launcher and shortcuts; CW login icon.
- Retains internal PowerShell engine, updater and data. Reinstall Setup to refresh shortcuts; interactive taskbar testing pending.
- Commit: b0afb0b4c7ff0637d71bb1badbd1f222c23c177e

## v9.13.10 - CW Smart Installer 1.0 (2026-12-14)
- Adds Inno Setup project, local GUI launcher, shortcuts, uninstaller and a GitHub Actions test build.
- Installed updater validates the engine and replaces it atomically in Program Files after the new window confirms readiness. Keeps portable mode and existing data.
- Unsigned installer; installation, actual application startup, updating and uninstall tests pending verification. No automatic Windows startup.
- Commit: b62d25db51682c1f730e59306330ef1c75771455

## v9.13.10 - Smart Performance Monitor 2.0 / Real Time (2026-12-14)
- Adds green CPU and gold RAM charts with up to 60 seconds of real history, adaptive scale and reused WPF shapes.
- 1000 ms readings and benchmark progress, LIVE indicator and monitoring state; pauses when minimized or leaving Settings, with no additional timer.
- Preserves Smart Benchmark, baselines and comparison; notes differing sampling intervals for older baselines. Windows WPF and overhead testing pending.
- Commit: d8ec1bb743a25c766e35843268f93f241e1ee2cf

## v9.13.10 - Smart Benchmark / Black & Gold Cards (2026-12-14)
- Redesigns Smart Performance with separate CPU/RAM cards, large readings, average/min/max, rounded buttons and 120-second progress.
- Persists last result and baseline with date and revision; compares CPU/RAM independently and displays Improved, Worsened, Unchanged or Mixed result. Tolerance: 0.05 CPU percentage points and 2 MB RAM.
- Preserves themes, ES/EN translations, existing timer and modules. Windows WPF visual testing pending.
- Commit: c79bea9016b5e31eb02aa137e42425e11fda25e4

## v9.13.10 - Smart Performance Monitor / Smart Benchmark (2026-12-14)
- Extends Smart Performance in Settings with process CPU/RAM and average, minimum and maximum across up to 40 recent samples.
- Optional 120-second benchmark, persistent local baseline, revision ID, CPU percentage-point and RAM MB differences. Cancels when leaving the panel or minimizing; reuses the existing 3-second timer.
- Compare measurements under matching conditions; excludes total Windows usage and child processes. Windows WPF testing pending.
- Commit: f39dbece1776219e3e250ae9f4327e2a787b4838

## v9.13.10 - Smart Performance Engine 2.0 (2026-12-14)
- Automatic visual timer scheduling suspends hidden panels and resumes refresh when visible; preserves updates, active operations, inventory and tray monitoring.
- Shares sensor readings for 750 ms, reuses chart and sensor rows, avoids identical inventory writes and visual updates; update polling runs only while a job is pending.
- Keeps existing UI, visible refresh intervals and features; no forced RAM cleanup or Windows changes. WPF tests and CPU/RAM measurements pending.
- Commit: 6392732db1226df401574bcdba4b96469a15807c

## v9.13.10 - Smart Tray Temperature 1.0 (2026-12-14)
- Optional Show temperatures switch in the system tray, off by default with per-user persistence.
- CPU, GPU and highest available SSD/HDD temperature; N/A when unavailable. Reuses the existing 2-second sensor timer while the menu is open, includes native fallback and preserves window state.
- Windows WPF testing pending.
- Commit: 7faf9861b8afa08cc29d7793ee79e0f9d314a77b

## v9.13.10 - Smart System Tray 2.1 / Window State Fix (2026-12-14)
- Preserves window size, position and maximized state when selecting tray actions; restores the last non-minimized state when reopening.
- Retains taskbar access, Black & Gold design and current version. Windows WPF testing pending.
- Commit: c2e3e7251ca71f0a2ca62fa0978d088370bae083

## v9.13.10 - Smart System Tray 2.0 (2026-12-14)
- Smart System Tray 2.0: custom Black & Gold WPF menu with header, status dot, icons, hover and native fallback.
- Commit: cbf07520ef133aca6a77108a8537f89d2133e98a

## v9.13.10 - Gold Live Tray (2026-12-14)
- Gold Live tray icon with gold ring, CW initials and green status dot.
- Commit: 6ddc66870ce533e0d34b7cb399a5d5f026a792d8

## v9.13.10 - Restart dialog fix (2026-12-14)
- Fixes restart timer null references using explicit context; closes previous window after modal returns.
- Commit: 008f3545d50392c868e2fa2505a77970a385d72a

## v9.13.10 - Update loop recovery (2026-12-14)
- Uses validated update launch commit as fingerprint fallback; explicitly types bytes.
- Commit: dee379c311c837322781d471a6d6826a40b6e2e9

## v9.13.10 - Update loop fix (2026-12-14)
- Fixes repeated update offers by excluding local UTF-8 BOM from Git fingerprint.
- Commit: f2bc71481667d33577460bbd1dade601665c3e57

## v9.13.10 - Smart System Tray 1.1 (2026-12-14)
- Preserves taskbar recovery on minimize, fallback icon and click to restore.
- Commit: 4b45fe8eb1aa7457105847bae3a030c19265f6fc

## v9.13.10 - Smart Update Detection 2.0 (2026-12-14)
- Compares running source Git blob with manifest in manual and automatic checks; never adopts remote commit as installed.
- Commit: 9c195ca4758363dca67a33ba57647e7871242684

## v9.13.10 - Smart Restart Engine 3.0 (2026-12-14)
- Redundant temporary readiness file and direct closure. Windows testing pending.
- Commit: 43c7f4b143cdca5117c3b5b98fb381a6bda4de8d

## v9.13.10 - Restart null reference fix (2026-12-14)
- Avoids null old-window reference using a directly bound Window.Close delegate; validates owner. Windows testing pending.
- Commit: d6579d4582afd63d875e5137f4237df572e6eed7

## v9.13.10 - Smart Restart Engine 2.0 (2026-12-14)
- Authorizes old window closure through a window resource after new instance confirmation; isolates visual indicators and dispatches closure. Windows testing pending.
- Commit: 71b456f87d9a400338ee592f05a1e64de8bef983

## v9.13.10 - Update Center callback fix (2026-12-14)
- Replaces indirect rendering scriptblock calls with named functions and explicit arguments to avoid invalid call operator errors in updater events. Windows testing pending.
- Commit: 4bbaacfc102ca81bd89f526a940cdefb72ba6fd5

## v9.13.10 - Global Gold Scrollbars 2.0 (2026-12-14)
- Extends Gold LED resources to 17 custom window and popup creation sites; native Windows dialogs retain their style. WPF testing pending.
- Commit: f41094117822311d729a64dc282a9f3222b78d2f

## v9.13.10 - Global Gold Scrollbars (2026-12-14)
- Reuses Apps Manager scrollbar style across the main window and Update Center: 10 px, gold glow, hover and drag states. Existing visibility and orientation retained. Independent dialogs not covered; WPF testing pending.
- Commit: 29867e7306bcbcdfdddd17eb994825d504cc8143

## v9.13.10 - Smart System Tray 1.0 (2026-12-14)
- Minimize to tray, double-click restore, bilingual dark/gold menu with shortcuts and normal exit. Reuses existing transparent logo with generic icon fallback.
- Update timer retained; native WinForms menu without custom neon border. Windows tests pending.
- Commit: 00c4c11752d693aa87968ac0c1d1d89d0a07b350

## v9.13.10 - Live Download UI (2026-12-14)
- Black & Gold download panel with large percentage, LIVE indicator, size, speed, ETA and five real stages; no simulator. WPF visual testing pending.
- Commit: e9e57dbd4dd091f4ab564ec72721e66d2255554c

## v9.13.10 - Smart Live Download Progress 2.0 (2026-12-14)
- Actual byte progress, average speed, estimated remaining time and downloaded size; 100 ms UI refresh and gold glow.
- 100% only after download completes with expected size; validation and restart retained. Fast downloads may skip percentages. WPF testing pending.
- Commit: 565cbfdee4df606ec4831026059401aa69b0ccae

## v9.13.10 - Smart Update Restart (2026-12-14)
- Waits for the replacement window to render using a Windows event before closing the previous instance, without a farewell dialog.
- Keeps the previous instance if startup fails or is not confirmed within five minutes. Both revisions must support the protocol. WPF testing pending.
- Commit: 5937de6ac5510adfc03514ea84caa4da15d5ef88

# English release notes

Older entries are available in the Spanish CHANGELOG.md; the English archive starts with the update engine changes below.

## v9.13.10 - Smart Bilingual Changelog (2026-12-14)
- Update Center loads English or Spanish release notes according to the selected interface language.
- English history starts with the recent update engine entries; older Spanish entries remain in the original archive.
- Windows WPF testing pending.

## v9.13.10 - Smart Update Engine 3.0 (2026-12-14)
- Checks every 30 seconds using a JSON manifest on GitHub Raw, removing REST requests from detection, menu and download.
- Commit-pinned download, blob and syntax validation retained. GitHub Actions publishes the manifest automatically.
- CDN propagation and workflow execution may delay detection. WPF and workflow tests pending.
- Commit: 6839a0c474af19f957833cb45a9b93b5fcc7040f

## v9.13.10 - Last Update Date (2026-12-14)
- Displays the local date and time of the last installed update in Update Center, in ES/EN, with gold styling.
- Persistent record when updater initialization is reached after restart; shows Not recorded if no record exists. WPF tests pending.
- Commit: de5ffb058ec7d072e02997b1e9fa53736ea2a8c3

## v9.13.10 - Smart Live Update Notification (2026-12-14)
- Asynchronous checks at startup and every 30 seconds; retains Black & Gold popup, ES/EN and one notification per commit.
- Automatic pause on GitHub limits (403/429). Without a startup commit, the first check establishes a session baseline.
- Version unchanged. Windows WPF tests pending.
- Commit: d7c03ea887da019625563d5c2d1baa620707bf9b

## v9.13.10 - Smart Changelog UI 2.0 (2026-12-14)
- Visual release notes with icons and color categories.
- Improved expandable history with separators and vertical scrolling.
- Basic Markdown and commit lines removed from the view. Heuristic classification; dates only when present in history. Scrollbar and WPF testing pending.
- Commit: 4ef68465eb3cff26b95e61f0481ed07d4b7c220a

## v9.13.10 - Smart Changelog Engine 1.0
- Added release notes panel, background loading of CHANGELOG.md and full history access.
- ES/EN interface; notes retained their original language. Shows the first section, not a diff between commits. WPF tests pending.
- Commit: 4eb6874c107a228fc4d0ae8a5614889d78748689

## v9.13.10 - Smart Update Progress 1.0
- Download and validation in a separate runspace; byte progress and connection, download, validation and restart stages using DispatcherTimer. Git and UTF-8 validation retained.
- Windows responsiveness, closing and restart tests pending. Fast downloads may complete between ticks.
- Commit: 1e7ec11fabea18622491dc072111308574c641f6

## v9.13.10 - Smart Update Notification 1.0
- Bottom-right Black & Gold popup, fade animation, 15-second timeout with progress bar, View update and Later buttons, ES/EN. Commit notification and LED retained.
- Optional sound not implemented; WPF positioning and animation tests pending.
- Commit: 9e4be9c9deb2b665e1702668c3d81e0aad54423d
