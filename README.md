# BrainFrame

An open-source, cross-platform **Second Brain + E-Reader** that combines
Obsidian-style knowledge management (markdown notes, graph view, backlinks,
tagging) with Supernote-style document reading and annotation (PDF, EPUB,
handwriting markup).

## Platforms

Built with Flutter for Windows, macOS, Linux, Android, and iOS. There is no
web target — see [docs/design/no-web.md](docs/design/no-web.md).
Raspberry Pi is a planned target and reuses the Linux desktop build: a
no-desktop Pi runs through [flutter-pi](docs/appimage.md), which is the
low-resource rehearsal for the eventual e-ink device. The e-ink panel itself
needs a different embedder — flutter-pi requires a GPU-backed DRM/KMS display,
which an SPI e-paper panel is not. See
[docs/design/eink-embedder.md](docs/design/eink-embedder.md).

## Architecture notes

- **Adaptive look & feel.** A single Material-based app leans on Flutter's
  built-in adaptive widgets, rendering a Cupertino feel on Apple platforms and
  Material elsewhere. The platform-to-design mapping lives in
  `lib/theme/design_language.dart` and is overridable, so one platform's theme
  is never forced onto another.
- **Desktop window state.** Desktop windows remember their size, position, and
  maximized state between launches (`lib/window/window_state.dart`). This is a
  no-op on mobile.
- **Accessibility first.** Custom widgets carry `Semantics` coverage, and the
  app respects system text scaling, high-contrast, reduce-motion, and bold-text
  preferences. See `.claude/rules/accessibility.md`.

## Getting started

```bash
flutter pub get
dart run flutter_launcher_icons   # regenerate platform launcher icons
flutter run -d linux              # or: chrome, windows, macos, android, ios
```

## Command-line options (desktop)

A few startup options are handy for development and testing on desktop targets
(they are ignored on mobile, which doesn't receive command-line
arguments):

| Option | Effect |
| --- | --- |
| `--engram <path>` | Open the engram at `<path>` at startup instead of the last-opened one. If the folder isn't an engram yet, a marker is created in place. The choice is transient — it isn't added to the registry or remembered next launch. |
| `--ignore-config` | Start without reading or writing saved configuration. Preferences are backed by an ephemeral in-memory store, so the engram registry, last-opened engram, window geometry, and theme are neither loaded nor overwritten. The engram container is swapped for an empty temporary directory too, so the session discovers **none** of your real engrams — nothing you own is named in the switcher, and anything you create lands in the throwaway container. |
| `--window-size <W>x<H>` | Open the window at that size in logical pixels (e.g. `1600x1000`) instead of the remembered one. Transient in both directions: the saved geometry is neither read nor overwritten, so a size used for a screen recording never becomes the size the app opens at afterwards. A malformed value is ignored and the other options still apply. |
| `--help`, `-h` | Print usage to the terminal and exit without starting the app. |

Pass them to a built binary directly, or through `flutter run`'s
`--dart-entrypoint-args` (comma-separated):

```bash
# Against a built binary:
build/linux/x64/debug/bundle/brainframe --engram /path/to/engram --ignore-config

# Through flutter run:
flutter run -d linux --dart-entrypoint-args=--engram=/path/to/engram,--ignore-config
```

Combining them — `--engram <fixture> --ignore-config` — opens a known engram in
a clean-slate session that leaves your real configuration untouched, which is
the intended testing setup. It is also the setup to use for screenshots and
demos: the session can name only the fixture and the built-ins, so a private
engram cannot appear in a capture.

## Development

Contributions flow through the worktree → branch → pull request workflow
described in `.claude/rules/git-workflow.md`.

Builds and setup are driven by the [`Makefile`](Makefile). Run `make` to list
its targets: a release and a debug build for each platform, machine setup, and
`make run`, which starts the Linux debug build on the test engram. Linux and
Raspberry Pi builds produce an AppImage, Windows an `.exe`, and Android an
`.apk`. The Windows `.exe` needs the files built beside it, so copy its whole
folder.

On Debian or Ubuntu, `make setup` runs an Ansible playbook,
`ansible/dev-environment.yml`. It installs the system packages (Flutter's Linux
build dependencies, AppImage packaging, and the `tool/appshot.sh` visual
verification stack) and the user-level tooling (uv, pre-commit,
markdownlint-cli2, coverde), wires the git hooks, adds the tool directories to
your PATH in `~/.profile`, and fetches the app's packages. If Flutter is missing
it installs the version `pubspec.yaml` pins in `~/flutter`; a Flutter you
already have is never changed, and the playbook stops if it is another version.
From the repo root:

```bash
sudo apt install ansible make
make setup
```

To build for a Raspberry Pi with no desktop, run `make setup-pi` as well. It
sets up cross-compilation on x86-64, or native tools on a 64-bit Raspberry Pi
OS, and installs the pinned Flutter if it is missing (see
[docs/appimage.md](docs/appimage.md#setting-up-the-build-machine)).

`make setup-check` and `make setup-pi-check` validate without changing anything.
macOS is not covered yet. On Windows, run `scripts/install.ps1` (add `-Check` to
validate only), and run `make` from Git Bash. The script installs Node, uv and
make through `winget`, the same lint and coverage tools as above, and the git
hooks. Flutter, Visual Studio's C++ tools and Windows' Developer Mode are yours
to set up: it checks each one and prints what to do.

On Windows, PowerShell's default execution policy blocks unsigned scripts. Run
the installer once with a bypass:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\install.ps1
```

or allow local scripts for your user permanently (standard developer setting, no
admin needed) so `scripts\install.ps1` runs directly thereafter:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

### Android emulator on this machine

`make local-emulator-debug` (or `local-emulator-release`) starts an Android
emulator here, builds the `.apk` while it boots, then installs and opens the app
in it. Run it again with the emulator up to install a new build.
`make local-emulator-stop` shuts the emulator down, and so does closing its
window.

It needs the Android SDK, with `emulator` and `adb` on your PATH, and a virtual
device, made in Android Studio's Device Manager or with `avdmanager`. It starts
the first one `emulator -list-avds` names; to pick another, name it once:

```bash
git config brainframe.emulatorAvd Pixel_9_API_36
```

The emulator runs on console port 5560, so these targets leave alone one you
started some other way. Its output goes to `build/local-emulator.log`. This is
Linux only for now.

### Android emulator on another machine

`make remote-emulator-debug` (or `remote-emulator-release`) builds the `.apk`
here, starts the Android emulator on another machine, installs and opens the app
there, and shows the emulator's screen in a window here. Run it again with the
window open to install a new build. `make remote-emulator-stop` shuts the
emulator down; closing the window does not.

Name the machine once. The setting stays in your clone's `.git/config`, so it is
never committed, and every worktree uses it:

```bash
git config brainframe.emulatorHost android-box.example
```

- **Here (Linux):** the Android SDK, with `adb` on your PATH, and `scrcpy`.
- **On the other machine:** SSH access, and a systemd user service named
  `android-emulator` that starts an x86-64 virtual device with no window, and
  an adb server on its usual port that outlives the SSH session. The variables
  above the `remote-emulator` targets in the [`Makefile`](Makefile) hold the
  names.

## Translations

BrainFrame is built to be translated — the interface, the built-in names, and
the tutorial/help guides. No coding required, and partial translations are
welcome (anything untranslated falls back to English). See the step-by-step
guide in [`lib/l10n/README.md`](lib/l10n/README.md).
