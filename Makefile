# BrainFrame builds. `make` on its own lists every target.
#
# Adding a target: give it a `## description` on its rule line and the list
# picks it up; a `##@ Heading` line starts a new group.
#
# Every platform has a -release and a -debug target, which ends by printing the
# path of what it built. Flutter cannot cross-compile desktop or iOS apps, so
# those targets refuse to run on the wrong machine. The Raspberry Pi targets
# for flutter-pi do cross-compile, from x86-64 Linux.
#
# Variables, given on the command line as `make pi4-release VERSION=1.2.3`:
#
#   VERSION             version in the AppImage (default: pubspec.yaml's)
#   CACHE_DIR           where downloaded AppImage tools and the flutter-pi
#                       toolchain are kept (default: build). Each git worktree
#                       has its own build/, so point this at the main
#                       checkout's to share one set. Also read from the
#                       environment.
#   FLUTTER_PI_BINARY   a flutter-pi to put in the Pi AppImage instead of our
#                       patched one; empty keeps flutterpi_tool's stock binary
#   EMULATOR_AVD        the virtual device the `local-emulator` targets start
#                       (default: the first `emulator -list-avds` names). Also
#                       read from the environment, or from
#                       `git config brainframe.emulatorAvd`.
#   EMULATOR_HOST       the machine whose Android emulator the
#                       `remote-emulator` targets use. Also read from the
#                       environment, or from `git config
#                       brainframe.emulatorHost`, which every worktree shares
#                       and no commit can contain.
#   ARGS                extra arguments for `run` and the `setup` targets
#
# docs/appimage.md explains the Linux packaging. On Windows, run make from Git
# Bash. macOS ships GNU make 3.81, which ignores .ONESHELL, so each line of the
# macOS, iOS and help recipes has to work as a shell of its own.

SHELL := bash
.SHELLFLAGS := -euo pipefail -c
.ONESHELL:
.DELETE_ON_ERROR:
.SUFFIXES:
# Flutter builds share .dart_tool and the generated plugin files.
.NOTPARALLEL:
.DEFAULT_GOAL := help

ifeq ($(OS),Windows_NT)
  HOST_OS := Windows
  ifeq ($(MSYSTEM),)
    $(error On Windows, run make from Git Bash)
  endif
else
  HOST_OS := $(shell uname -s)
endif
# AppImage spelling; macOS and some kernels call aarch64 arm64.
HOST_ARCH := $(patsubst arm64,aarch64,$(shell uname -m))

# ── The app, as the repo describes it ───────────────────────────────────────
cmake_value = $(shell sed -n 's/^set($(1) "\([^"]*\)").*/\1/p' linux/CMakeLists.txt)
APP_NAME := BrainFrame
BIN_NAME := $(call cmake_value,BINARY_NAME)
APP_ID   := $(call cmake_value,APPLICATION_ID)
# `version: 1.2.3+4`, without the build number.
VERSION  := $(shell sed -n 's/^version: *\([^ +]*\).*/\1/p' pubspec.yaml)

CACHE_DIR ?= build

# In a recipe: the part of `<platform>-<mode>` after the dash, and the two
# things a debug build does differently (docs/debug-build-identity.md).
MODE     = $(lastword $(subst -, ,$@))
if_debug = $(if $(filter debug,$(MODE)),$(1))

# $(call need,TOOLS,TARGET): stop early, naming the setup target to run.
need = for tool in $(1); do command -v $$tool >/dev/null || { echo "error: no $$tool; run: make $(2)" >&2; exit 1; }; done

##@ General

.PHONY: help
help: ## List the targets (the default)
	@awk 'BEGIN { FS = ":.*## " } /^##@ / { printf "\n%s\n", substr($$0, 5) } /^[a-z0-9][a-z0-9 -]*:.*## / { printf "  %-24s %s\n", $$1, $$2 }' $(MAKEFILE_LIST)

# Debug build on the committed fixture engram with a throwaway config, so a
# session never touches your own engrams or settings. KEEP_CONFIG=1 uses the
# saved config. The size and the scale of 1 match tool/appshot.sh, so a
# recording lines up with its screenshots: change them together. --engram is
# absolute because the app resolves it against its own working directory.
WINDOW_SIZE := 1600x1000
KEEP_CONFIG :=
.PHONY: run
run: _on-linux ## Run the Linux debug build on the test engram
	@exec env GDK_SCALE=1 GDK_DPI_SCALE=1 flutter run -d linux \
	  --dart-entrypoint-args="--engram=$(CURDIR)/test/fixtures/engram" \
	  --dart-entrypoint-args="--window-size=$(WINDOW_SIZE)" \
	  $(if $(KEEP_CONFIG),,--dart-entrypoint-args=--ignore-config) $(ARGS)

# -K asks for the sudo password that installing packages needs.
PLAYBOOK := ansible-playbook -K -i localhost,
.PHONY: setup setup-check setup-pi setup-pi-check
setup: _on-linux _have-ansible ## Set up this machine for development (Debian/Ubuntu)
	$(PLAYBOOK) ansible/dev-environment.yml $(ARGS)
setup-check: _on-linux _have-ansible ## Report what setup would change
	$(PLAYBOOK) ansible/dev-environment.yml --check $(ARGS)
setup-pi: _on-linux _have-ansible ## Set up this machine for the Raspberry Pi builds
	$(PLAYBOOK) ansible/flutter-pi.yml $(ARGS)
setup-pi-check: _on-linux _have-ansible ## Report what setup-pi would change
	$(PLAYBOOK) ansible/flutter-pi.yml --check $(ARGS)

##@ Linux desktop: an AppImage for this machine's architecture

linux-release: ## Release AppImage
linux-debug: ## Debug AppImage; installs beside the release one

##@ Raspberry Pi without a desktop (flutter-pi): an arm64 AppImage

pi-release: CPU := generic
pi-release: ## Release AppImage for any 64-bit Pi
pi3-release: CPU := pi3
pi3-release: ## Release AppImage tuned for the Pi 3 and Zero 2 W
pi4-release: CPU := pi4
pi4-release: ## Release AppImage tuned for the Pi 4
pi5-release: CPU := pi5
pi5-release: ## Release AppImage tuned for the Pi 5
pi-debug: CPU := generic
pi-debug: ## Debug AppImage for any 64-bit Pi
# There is no CPU-tuned debug engine, so one image is every board's.
.PHONY: pi3-debug pi4-debug pi5-debug
pi3-debug: pi-debug ## The same image as pi-debug
pi4-debug: pi-debug ## The same image as pi-debug
pi5-debug: pi-debug ## The same image as pi-debug
.PHONY: flutter-pi clean-flutter-pi
flutter-pi: ## Build only our patched flutter-pi
clean-flutter-pi: ## Remove it and its toolchain, keeping the downloads

##@ Windows: an .exe, which needs the files beside it (build on Windows)

.PHONY: windows-release windows-debug
windows-release: ## Release .exe
windows-debug: ## Debug .exe
windows-release windows-debug: _on-windows
	@flutter build windows --$(MODE)
	@echo "Built build/windows/x64/runner/$(if $(call if_debug,1),Debug,Release)/$(BIN_NAME).exe"

##@ Android: an .apk (build on any machine with the Android SDK)

.PHONY: android-release android-debug
android-release: ## Release .apk, signed with the debug key for now
android-debug: ## Debug .apk; installs beside the release one
android-release android-debug:
	@flutter build apk --$(MODE)
	@echo "Built build/app/outputs/flutter-apk/app-$(MODE).apk"

##@ Android emulator on this machine, in a window of its own (run on Linux)

# The emulator and adb come with the Android SDK. README.md ("Android emulator
# on this machine") covers the setup. The console port is pinned, so the serial
# is known and these targets never touch an emulator started some other way,
# which takes 5554 first. It has to be even, from 5554 to 5682.
EMULATOR_AVD       ?= $(shell git config brainframe.emulatorAvd)
LOCAL_EMULATOR_PORT := 5560
LOCAL_EMULATOR_SERIAL := emulator-$(LOCAL_EMULATOR_PORT)
LOCAL_EMULATOR_LOG := build/local-emulator.log
LOCAL_EMULATOR_PID := build/local-emulator.pid
# True when adb lists it, booted or not.
local_emulator_listed = adb devices | grep -q '^$(LOCAL_EMULATOR_SERIAL)[[:space:]]'

.PHONY: local-emulator-release local-emulator-debug local-emulator-stop _local-emulator-tools _local-emulator-start
local-emulator-release: _local-emulator-start android-release ## Build the release .apk, then install and open it in the emulator here
local-emulator-debug: _local-emulator-start android-debug ## Build the debug .apk, then install and open it in the emulator here
local-emulator-stop: ## Shut the emulator here down

_local-emulator-tools: _on-linux
	@for tool in emulator adb; do
	  command -v $$tool >/dev/null || { echo "error: no $$tool on the PATH; it comes with the Android SDK" >&2; exit 1; }
	done

# Before the build, so the emulator boots in the meantime. One that is already
# up is used as it is, so a second run installs into it; unless we started it,
# its pid is unknown and only the deadline catches it dying. setsid takes it
# out of make's process group, so a Ctrl+C during the build does not kill it,
# and keeps the pid, which the boot wait uses to notice an emulator that died.
_local-emulator-start: _local-emulator-tools
	@if $(local_emulator_listed); then
	  kill -0 "$$(cat "$(LOCAL_EMULATOR_PID)" 2>/dev/null)" 2>/dev/null || rm -f "$(LOCAL_EMULATOR_PID)"
	  exit 0
	fi
	avd="$(EMULATOR_AVD)"
	[ -n "$$avd" ] || avd=$$(emulator -list-avds | head -n 1)
	[ -n "$$avd" ] || { echo "error: no Android virtual device; make one in Android Studio's Device Manager, or with avdmanager" >&2; exit 1; }
	echo "==> starting the emulator ($$avd)"
	mkdir -p build
	nohup setsid emulator -avd "$$avd" -port $(LOCAL_EMULATOR_PORT) >"$(LOCAL_EMULATOR_LOG)" 2>&1 </dev/null &
	echo $$! >"$(LOCAL_EMULATOR_PID)"

local-emulator-release local-emulator-debug:
	@export ANDROID_SERIAL=$(LOCAL_EMULATOR_SERIAL)
	echo "==> waiting for Android to boot"
	deadline=$$((SECONDS + $(EMULATOR_BOOT_SECONDS)))
	until [ "$$(timeout 10 adb shell getprop sys.boot_completed 2>/dev/null </dev/null | tr -d '\r')" = 1 ]; do
	  pid=$$(cat "$(LOCAL_EMULATOR_PID)" 2>/dev/null || true)
	  if [ $$SECONDS -ge $$deadline ] || { [ -n "$$pid" ] && ! kill -0 "$$pid" 2>/dev/null; }; then
	    echo "error: no booted $(LOCAL_EMULATOR_SERIAL); adb says:" >&2
	    timeout 10 adb devices >&2 || true
	    echo "The emulator's log ($(LOCAL_EMULATOR_LOG)):" >&2
	    tail -n 20 "$(LOCAL_EMULATOR_LOG)" >&2 || true
	    exit 1
	  fi
	  sleep 2
	done
	echo "==> installing"
	adb install -r build/app/outputs/flutter-apk/app-$(MODE).apk
	adb shell am start -S -W -n $(APP_ID)$(call if_debug,.debug)/$(APP_ID).MainActivity
	echo "Closing the emulator's window shuts it down, as does make local-emulator-stop."

# Like closing its window, this saves a snapshot, which makes the next start
# quick.
local-emulator-stop: _local-emulator-tools
	@if ! $(local_emulator_listed); then echo "No emulator is running on port $(LOCAL_EMULATOR_PORT)"; exit 0; fi
	adb -s $(LOCAL_EMULATOR_SERIAL) emu kill >/dev/null
	deadline=$$((SECONDS + 60))
	while $(local_emulator_listed); do
	  [ $$SECONDS -lt $$deadline ] || { echo "error: $(LOCAL_EMULATOR_SERIAL) is still running a minute later" >&2; exit 1; }
	  sleep 1
	done
	rm -f "$(LOCAL_EMULATOR_PID)"
	echo "Stopped the emulator"

##@ Android emulator on another machine, over SSH (run on Linux)

# The host needs adb, and an emulator that the systemd user service named here
# starts. README.md ("Android emulator on another machine") covers the setup.
EMULATOR_HOST    ?= $(shell git config brainframe.emulatorHost)
EMULATOR_SERVICE := android-emulator
EMULATOR_SERIAL  := emulator-5554
EMULATOR_BOOT_SECONDS := 300
EMULATOR_LOG     := build/emulator.log

.PHONY: remote-emulator-release remote-emulator-debug remote-emulator-stop _emulator-host _emulator-start
remote-emulator-release: _emulator-start android-release ## Build the release .apk, then install and open it there
remote-emulator-debug: _emulator-start android-debug ## Build the debug .apk, then install and open it there
remote-emulator-stop: ## Shut the emulator down; it uses a few GB while it runs

# One SSH connection, left open for a while after its last use, carries every
# command, the host's adb server and the screen. So there is one sign-in.
#
# ClearAllForwardings leaves out any forwards ~/.ssh/config has for the host: a
# second copy of one can fail, or take the first away from another session.
EMULATOR_ADB_PORT    := 5038
EMULATOR_SCREEN_PORT := 27183
emulator_socket = $(or $(XDG_RUNTIME_DIR),$(HOME)/.ssh)/brainframe-emulator-$(EMULATOR_HOST).sock
on_emulator_host = ssh -S "$(emulator_socket)" -o ControlMaster=auto -o ControlPersist=10m \
  -o ClearAllForwardings=yes -o ForwardAgent=no "$(EMULATOR_HOST)"

_emulator-host: _on-linux
	@[ -n "$(EMULATOR_HOST)" ] || { echo "error: no emulator host set; run: git config brainframe.emulatorHost <hostname>" >&2; exit 1; }
	for tool in ssh adb scrcpy; do
	  command -v $$tool >/dev/null || { echo "error: no $$tool on the PATH" >&2; exit 1; }
	done

# Before the build, so that signing in is the first thing that happens and the
# emulator boots in the meantime.
_emulator-start: _emulator-host
	@echo "==> starting the emulator (SSH may want your key or password)"
	$(on_emulator_host) systemctl --user start $(EMULATOR_SERVICE)

# The ports are added to the open connection, which ignores ones it already
# has. -F /dev/null because ClearAllForwardings would drop these too. The lock
# is held by the open window, so a second run installs into that one. The
# adb connection can reset, mostly soon after the emulator starts, and scrcpy
# then exits with 2, or with 1 if it was still starting. So it is reopened,
# until you close it (0) or it fails to start five times, as it does after
# remote-emulator-stop.
remote-emulator-release remote-emulator-debug:
	@$(on_emulator_host) true
	ssh -F /dev/null -S "$(emulator_socket)" -O forward \
	  -L 127.0.0.1:$(EMULATOR_ADB_PORT):localhost:5037 \
	  -L 127.0.0.1:$(EMULATOR_SCREEN_PORT):localhost:$(EMULATOR_SCREEN_PORT) "$(EMULATOR_HOST)" \
	  || { echo "error: ports $(EMULATOR_ADB_PORT) and $(EMULATOR_SCREEN_PORT) have to be free here; is another tunnel open?" >&2; exit 1; }
	export ADB_SERVER_SOCKET=tcp:127.0.0.1:$(EMULATOR_ADB_PORT) ANDROID_SERIAL=$(EMULATOR_SERIAL)
	echo "==> waiting for Android to boot"
	deadline=$$((SECONDS + $(EMULATOR_BOOT_SECONDS)))
	until [ "$$(timeout 10 adb shell getprop sys.boot_completed 2>/dev/null </dev/null | tr -d '\r')" = 1 ]; do
	  if [ $$SECONDS -ge $$deadline ] || ! $(on_emulator_host) systemctl --user --quiet is-active $(EMULATOR_SERVICE); then
	    echo "error: no booted $(EMULATOR_SERIAL) on the host's adb server, which says:" >&2
	    timeout 10 adb devices >&2 || true
	    echo "The emulator's log:" >&2
	    $(on_emulator_host) journalctl --user -u $(EMULATOR_SERVICE) -n 20 --no-pager >&2
	    exit 1
	  fi
	  sleep 2
	done
	echo "==> installing"
	adb install -r build/app/outputs/flutter-apk/app-$(MODE).apk
	adb shell am start -S -W -n $(APP_ID)$(call if_debug,.debug)/$(APP_ID).MainActivity
	nohup flock -n "$(emulator_socket).lock" bash -c 'failures=0
	  while [ $$failures -lt 5 ]; do
	    scrcpy --force-adb-forward --port=$(EMULATOR_SCREEN_PORT) --window-title="$(APP_NAME) (Android)"
	    case $$? in 0) exit ;; 2) failures=0 ;; *) failures=$$((failures + 1)) ;; esac
	    sleep 3
	  done' \
	  >>"$(EMULATOR_LOG)" 2>&1 </dev/null &
	echo "Its screen is in the '$(APP_NAME) (Android)' window (log: $(EMULATOR_LOG))."
	echo "Closing that leaves the emulator running; make remote-emulator-stop shuts it down."

# Stopping it saves a snapshot, which makes the next start quick.
remote-emulator-stop: _emulator-host
	@$(on_emulator_host) systemctl --user stop $(EMULATOR_SERVICE)
	echo "Stopped the emulator"

##@ macOS and iOS: an .app (build on a Mac)

.PHONY: macos-release macos-debug ios-release ios-debug
macos-release: ## Release .app, not notarized
macos-debug: ## Debug .app
macos-release macos-debug: _on-macos
	@flutter build macos --$(MODE)
	@echo "Built in build/macos/Build/Products/$(if $(call if_debug,1),Debug,Release)/"
ios-release: ## Release .app, unsigned: sign it in Xcode to install it
ios-debug: ## Debug .app, unsigned
ios-release ios-debug: _on-macos
	@flutter build ios --$(MODE) --no-codesign
	@echo "Built in build/ios/iphoneos/"

# ── Checks the targets above start with ─────────────────────────────────────
on_os = @[ "$(HOST_OS)" = "$(1)" ] || { echo "error: this target builds only on $(2); this is $(HOST_OS)" >&2; exit 1; }

.PHONY: _on-linux _on-macos _on-windows _have-ansible _pub-get
_on-linux: ; $(call on_os,Linux,Linux)
_on-macos: ; $(call on_os,Darwin,macOS)
_on-windows: ; $(call on_os,Windows,Windows)
_have-ansible:
	@command -v ansible-playbook >/dev/null || { echo "error: no ansible-playbook; run: sudo apt install ansible" >&2; exit 1; }
# `flutter build` does this itself; flutterpi_tool does not. It also repairs a
# package map left pointing at a Flutter SDK that has since moved.
_pub-get:
	@flutter pub get --enforce-lockfile

# ════════════════════════════════════════════════════════════════════════════
# The Linux builds, down to the end of the file
# ════════════════════════════════════════════════════════════════════════════
ifeq ($(HOST_OS),Linux)

# ── Pinned AppImage tools ───────────────────────────────────────────────────
# Upstream publishes only rolling `continuous` releases, so the checksum is the
# pin. Each file is kept under a directory named for its checksum: changing a
# pin here is what downloads the new one. docs/appimage.md ("Bumping the pinned
# tools") says how to verify a new checksum before accepting it.
GH := https://github.com

LINUXDEPLOY_x86_64   := 36afdc02a991409fc418c110ecc23b1d0e89b792b437551d64a165c585efb0a1
LINUXDEPLOY_aarch64  := 25703f02796c400e02126d3caa844048f6bc9701e38a723e3f2644346ecec287
APPIMAGETOOL_x86_64  := e8c1169c4af66c3184d7ee110713d4be04befe671fa358e2c1591ee840553b03
APPIMAGETOOL_aarch64 := d6a061996de690434996c2a523eafedd0a23780aaf02d69ce364537e71607e94
# The runtime is embedded in the AppImage, so it follows the target.
RUNTIME_x86_64       := 617aa77314d57c8b8e4fae9c3f0b35af7b30d5529cb69e98f64f92510ed98a46
RUNTIME_aarch64      := 9a72a744d221576c9347ec074243acc5c3c7568896b12714e0e82e9f0bf47900
# The GTK plugin is a script with no releases: pinned to a commit as well.
GTK_PLUGIN           := b0f4cbc684a0103a9651f0955b635eaea0096b3a66c0f5a2c2aa337960375171
GTK_PLUGIN_COMMIT    := 7a3fbc31a9e5075073ff8790f26effbac5f84453

TOOLS_DIR     := $(CACHE_DIR)/appimage/tools
linuxdeploy   := $(TOOLS_DIR)/$(LINUXDEPLOY_$(HOST_ARCH))/linuxdeploy-$(HOST_ARCH).AppImage
gtk_plugin    := $(TOOLS_DIR)/$(GTK_PLUGIN)/linuxdeploy-plugin-gtk.sh
appimagetool  := $(TOOLS_DIR)/$(APPIMAGETOOL_$(HOST_ARCH))/appimagetool-$(HOST_ARCH).AppImage
linux_runtime := $(TOOLS_DIR)/$(RUNTIME_$(HOST_ARCH))/runtime-$(HOST_ARCH)
pi_runtime    := $(TOOLS_DIR)/$(RUNTIME_aarch64)/runtime-aarch64

$(linuxdeploy):  URL = $(GH)/linuxdeploy/linuxdeploy/releases/download/continuous/$(@F)
$(gtk_plugin):   URL = https://raw.githubusercontent.com/linuxdeploy/linuxdeploy-plugin-gtk/$(GTK_PLUGIN_COMMIT)/$(@F)
$(appimagetool): URL = $(GH)/AppImage/appimagetool/releases/download/continuous/$(@F)
$(linux_runtime) $(pi_runtime): URL = $(GH)/AppImage/type2-runtime/releases/download/continuous/$(@F)

# `sort` because the two runtimes are one file on an aarch64 host.
$(sort $(linuxdeploy) $(gtk_plugin) $(appimagetool) $(linux_runtime) $(pi_runtime)):
	@echo "==> downloading $(@F)"
	mkdir -p "$(@D)"
	curl -fsSL --retry 3 -o "$@.part" "$(URL)"
	actual="$$(sha256sum "$@.part" | cut -d' ' -f1)"
	if [ "$$actual" != "$(notdir $(@D))" ]; then
	  rm "$@.part"
	  echo "error: checksum mismatch for $(@F)" >&2
	  echo "  pinned     $(notdir $(@D))" >&2
	  echo "  downloaded $$actual" >&2
	  echo "Upstream may have republished it: docs/appimage.md, 'Bumping the pinned tools'" >&2
	  exit 1
	fi
	chmod +x "$@.part"
	mv "$@.part" "$@"

# ── Shared by both kinds of AppImage ────────────────────────────────────────
# A debug image carries the debug identity and icon, so it can be integrated
# into a desktop beside the release one.
APPDIR     = build/appimage/AppDir-$@
app_id     = $(APP_ID)$(call if_debug,.debug)
icon_name  = $(BIN_NAME)$(call if_debug,-dev)
icon_file  = linux/packaging/brainframe$(call if_debug,-dev)-512.png
appdir_desktop = $(APPDIR)/usr/share/applications/$(app_id).desktop
appdir_icon    = $(APPDIR)/usr/share/icons/hicolor/512x512/apps/$(icon_name).png

define start_appdir
echo "==> assembling $(APPDIR)"
rm -rf "$(APPDIR)"
mkdir -p "$(APPDIR)/usr/bin" "$(APPDIR)/usr/lib" "$(dir $(appdir_desktop))" "$(dir $(appdir_icon))"
sed -e 's/^Icon=.*/Icon=$(icon_name)/' -e 's/^StartupWMClass=.*/StartupWMClass=$(app_id)/' \
  "linux/packaging/$(APP_ID).desktop" > "$(appdir_desktop)"
cp "$(icon_file)" "$(appdir_icon)"
endef

# $(call pack,ARCH,RUNTIME,OUTPUT)
#
# Our static runtime is what lets the result start on both FUSE 2 and FUSE 3
# systems. appimagetool is an AppImage too, and APPIMAGE_EXTRACT_AND_RUN has it
# unpack itself, so building needs no FUSE. It takes ARCH and VERSION from the
# environment only. Without VERSION it still succeeds, but no AppImage manager
# can then tell which version is installed.
define pack
echo "==> packaging"
rm -f "$(3)"
APPIMAGE_EXTRACT_AND_RUN=1 ARCH=$(1) VERSION="$(VERSION)" \
  "$(appimagetool)" --runtime-file "$(2)" "$(APPDIR)" "$(3)"
echo "Built $(3)"
endef

# ── The Linux desktop AppImage ──────────────────────────────────────────────
# Built on the architecture it is for: an aarch64 one needs an aarch64 machine.
FLUTTER_ARCH := $(if $(filter aarch64,$(HOST_ARCH)),arm64,x64)
linux_bundle = build/linux/$(FLUTTER_ARCH)/$(MODE)/bundle
linux_output = build/appimage/$(APP_NAME)-$(VERSION)-$(HOST_ARCH)$(call if_debug,-debug).AppImage

# Sourced by AppRun, to put on the search path the libraries dart:ffi opens by
# bare name (libsqlite3.so). linuxdeploy moves only the ones the binary links.
define APPRUN_HOOK
export LD_LIBRARY_PATH="$${APPDIR}/usr/bin/lib:$${LD_LIBRARY_PATH:-}"
endef

# Flutter's binary wants data/ and lib/ beside it, so the bundle goes into
# usr/bin whole; linuxdeploy then adds GTK and the rest to usr/lib.
#
# The hook has to exist before linuxdeploy runs. linuxdeploy writes AppRun with
# a line for each hook it finds at that moment, and one added later is never
# sourced: the app then starts but cannot open metadata.db, and says nothing.
# The grep makes that a build failure.
.PHONY: linux-release linux-debug
linux-release linux-debug: $(linuxdeploy) $(gtk_plugin) $(appimagetool) $(linux_runtime)
	@$(call need,flutter patchelf file desktop-file-validate,setup)
	flutter build linux --$(MODE)
	$(start_appdir)
	cp -a "$(linux_bundle)/." "$(APPDIR)/usr/bin/"
	mkdir "$(APPDIR)/apprun-hooks"
	cat > "$(APPDIR)/apprun-hooks/10-flutter-libs.sh" <<'HOOK'
	$(APPRUN_HOOK)
	HOOK
	echo "==> bundling the libraries it needs"
	PATH="$(abspath $(dir $(gtk_plugin))):$$PATH" \
	  APPIMAGE_EXTRACT_AND_RUN=1 ARCH=$(HOST_ARCH) DEPLOY_GTK_VERSION=3 \
	  "$(linuxdeploy)" --appdir "$(APPDIR)" \
	    --executable "$(APPDIR)/usr/bin/$(BIN_NAME)" \
	    --library "$(APPDIR)/usr/bin/lib/libflutter_linux_gtk.so" \
	    --desktop-file "$(appdir_desktop)" \
	    --icon-file "$(appdir_icon)" \
	    --plugin gtk
	grep -q 10-flutter-libs.sh "$(APPDIR)/AppRun" \
	  || { echo "error: AppRun does not source 10-flutter-libs.sh" >&2; exit 1; }
	$(call pack,$(HOST_ARCH),$(linux_runtime),$(linux_output))

# ── The flutter-pi AppImage ─────────────────────────────────────────────────
# Nothing is bundled here beyond what flutterpi_tool produces. The Mesa
# libraries have to be the Pi's own, to match its GPU, and the rest are
# ordinary packages (docs/appimage.md lists them). So no linuxdeploy, and any
# machine can build it.
FLUTTERPI_TOOL := $(or $(shell command -v flutterpi_tool),$(or $(PUB_CACHE),$(HOME)/.pub-cache)/bin/flutterpi_tool)
FLUTTER_PI_DIR := $(CACHE_DIR)/flutter-pi-patched
flutter_pi     := $(FLUTTER_PI_DIR)/arm64/flutter-pi
FLUTTER_PI_BINARY := $(flutter_pi)

# flutterpi_tool's name for the engine, and for its output directory.
pi_target = $(if $(filter generic,$(CPU)),aarch64-generic,$(CPU)-64)
pi_bundle = build/flutter-pi/$(pi_target)
pi_output = build/appimage/$(APP_NAME)-$(VERSION)-flutterpi-$(pi_target)$(call if_debug,-debug).AppImage
pi_libdir = $(APPDIR)/usr/lib/$(BIN_NAME)

# The old bundle goes first because release and debug builds of the generic
# target share a directory, and the launcher tells them apart by app.so.
#
# The bundle is copied whole: flutter-pi and dart:ffi find files by their place
# in it (see tool/appimage/flutterpi-launcher.sh). The manifest check is for
# libsqlite3.so, without which every engram opens with no metadata.db and no
# error.
pi_targets := pi-release pi3-release pi4-release pi5-release pi-debug
.PHONY: $(pi_targets)
$(pi_targets): _pub-get $(appimagetool) $(pi_runtime) $(FLUTTER_PI_BINARY)
	@$(call need,"$(FLUTTERPI_TOOL)" file,setup-pi)
	rm -rf "$(pi_bundle)"
	"$(FLUTTERPI_TOOL)" build --arch=arm64 --cpu=$(CPU) --$(MODE)
	grep -q libsqlite3 "$(pi_bundle)/NativeAssetsManifest.json" \
	  || { echo "error: $(pi_bundle) has no libsqlite3.so" >&2; exit 1; }
	$(start_appdir)
	cp -a "$(pi_bundle)" "$(pi_libdir)"
	rm -f "$(pi_libdir)/.last_build_id"
	$(if $(FLUTTER_PI_BINARY),install -m 0755 "$(FLUTTER_PI_BINARY)" "$(pi_libdir)/flutter-pi")
	file -b "$(pi_libdir)/flutter-pi" | grep -q 'ARM aarch64' \
	  || { echo "error: the flutter-pi binary is not for arm64" >&2; exit 1; }
	install -m 0755 tool/appimage/flutterpi-launcher.sh "$(APPDIR)/usr/bin/$(BIN_NAME)"
	install -m 0755 tool/appimage/flutterpi-console-guard.py "$(APPDIR)/usr/bin/$(BIN_NAME)-console-guard"
	ln -s "usr/bin/$(BIN_NAME)" "$(APPDIR)/AppRun"
	ln -s "$(appdir_desktop:$(APPDIR)/%=%)" "$(APPDIR)/$(app_id).desktop"
	ln -s "$(appdir_icon:$(APPDIR)/%=%)" "$(APPDIR)/$(icon_name).png"
	ln -s "$(icon_name).png" "$(APPDIR)/.DirIcon"
	$(call pack,aarch64,$(pi_runtime),$(pi_output))

# ── Our patched flutter-pi ──────────────────────────────────────────────────
# The one flutterpi_tool downloads corrupts text fields, among other things;
# docs/appimage.md covers each patch. On an arm64 machine this uses the
# system's linker and -dev packages. Anywhere else, clang cross-compiles
# against Debian's own arm64 packages, unpacked under $(FLUTTER_PI_DIR) and not
# installed, so the binary asks for the library versions Raspberry Pi OS has.
#
# The tag is the release flutterpi_tool downloads, so that flutter-pi and the
# engine match. Flutter's bin/cache/flutter-pi.stamp names it.
FLUTTER_PI_TAG  := release/1.1.1
FLUTTER_PI_REPO := $(GH)/ardera/flutter-pi.git
DEBIAN_MIRROR   := https://deb.debian.org/debian
DEBIAN_SUITE    := trixie
TRIPLE          := aarch64-linux-gnu

# Off: what BrainFrame does not use and the Pi would need a package for.
# TRY_ENABLE_OPENGL=OFF makes missing EGL or GLES headers an error; by default
# they quietly produce a flutter-pi with no GPU rendering.
FLUTTER_PI_OPTIONS := \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_GSTREAMER_VIDEO_PLAYER_PLUGIN=OFF \
  -DBUILD_GSTREAMER_AUDIO_PLAYER_PLUGIN=OFF \
  -DENABLE_SESSION_SWITCHING=OFF \
  -DENABLE_VULKAN=OFF \
  -DTRY_ENABLE_OPENGL=OFF \
  -DLTO=OFF

# The userland's architecture: a 32-bit Raspberry Pi OS has a 64-bit kernel.
native := $(filter arm64,$(shell dpkg --print-architecture 2>/dev/null))

fp_src      := $(FLUTTER_PI_DIR)/src
fp_build    := $(fp_src)/build$(if $(native),-native)
fp_debs     := $(FLUTTER_PI_DIR)/cache
fp_sysroot  := $(FLUTTER_PI_DIR)/sysroot-$(DEBIAN_SUITE)-arm64
fp_binutils := $(FLUTTER_PI_DIR)/binutils-arm64

# What decides the binary's contents. It is rebuilt when this differs from the
# copy saved beside it, so a new, edited or deleted patch is never missed.
fp_patches := $(sort $(wildcard tool/appimage/patches/*.patch))
fp_inputs  := $(FLUTTER_PI_REPO) $(FLUTTER_PI_TAG) $(if $(native),native,$(DEBIAN_SUITE)) \
  $(strip $(FLUTTER_PI_OPTIONS)) $(shell cat /dev/null $(fp_patches) | sha256sum | cut -d' ' -f1)
fp_current := $(shell [ "$$(cat $(flutter_pi).inputs 2>/dev/null)" = "$(strip $(fp_inputs))" ] && echo yes)

flutter-pi: $(flutter_pi)
clean-flutter-pi:
	rm -rf "$(FLUTTER_PI_DIR)/arm64" "$(fp_src)" "$(FLUTTER_PI_DIR)"/sysroot-* "$(fp_binutils)"

.PHONY: _rebuild
_rebuild: ;
$(flutter_pi): $(if $(fp_current),,_rebuild) | $(if $(native),,$(fp_sysroot) $(fp_binutils))
	@$(call need,clang cmake ninja git file pkg-config,setup-pi)
	src="$(abspath $(fp_src))"
	if [ "$$(git -C "$$src" rev-parse -q --verify HEAD)" != \
	     "$$(git -C "$$src" rev-parse -q --verify "refs/tags/$(FLUTTER_PI_TAG)^{commit}")" ] \
	    || [ ! -d "$$src/.git" ]; then
	  echo "==> cloning flutter-pi $(FLUTTER_PI_TAG)"
	  rm -rf "$$src"
	  git -c advice.detachedHead=false clone -q --depth 1 --branch "$(FLUTTER_PI_TAG)" "$(FLUTTER_PI_REPO)" "$$src"
	fi
	git -C "$$src" checkout -q -- .
	git -C "$$src" clean -fdq -e /build -e /build-native
	for patch in $(abspath $(fp_patches)); do
	  echo "==> applying $${patch##*/}"
	  git -C "$$src" apply "$$patch"
	done
	$(if $(native),$(fp_native_setup),$(fp_cross_setup))
	echo "==> compiling flutter-pi ($(if $(native),native,cross))"
	cmake -S "$$src" -B "$(fp_build)" -G Ninja "$${host_options[@]}" $(FLUTTER_PI_OPTIONS) >/dev/null
	ninja --quiet -C "$(fp_build)" flutter-pi
	file -b "$(fp_build)/flutter-pi" | grep -q 'ARM aarch64' \
	  || { echo "error: the result is not an arm64 binary" >&2; exit 1; }
	mkdir -p "$(@D)"
	install -m 0755 "$(fp_build)/flutter-pi" "$@"
	echo '$(strip $(fp_inputs))' > "$@.inputs"

define fp_native_setup
host_options=(-DCMAKE_C_COMPILER=clang -DCMAKE_CXX_COMPILER=clang++)
endef

# clang can already target arm64; it lacks an assembler, a linker, and the
# libraries to link. binutils' own libraries come in its package.
define fp_cross_setup
sysroot="$(abspath $(fp_sysroot))"
binutils="$(abspath $(fp_binutils))"
gcc_dir="$$(ls -d "$$sysroot"/usr/lib/gcc/$(TRIPLE)/* | tail -1)"
toolchain="$(abspath $(FLUTTER_PI_DIR))/toolchain-arm64.cmake"
cat > "$$toolchain" <<CMAKE
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)
set(CMAKE_C_COMPILER clang)
set(CMAKE_C_COMPILER_TARGET $(TRIPLE))
set(CMAKE_CXX_COMPILER clang++)
set(CMAKE_CXX_COMPILER_TARGET $(TRIPLE))
set(CMAKE_SYSROOT "$$sysroot")
set(CMAKE_AR "$$binutils/usr/bin/$(TRIPLE)-ar" CACHE FILEPATH "" FORCE)
set(CMAKE_RANLIB "$$binutils/usr/bin/$(TRIPLE)-ranlib" CACHE FILEPATH "" FORCE)
set(_flags "-B$$binutils/usr/bin -fuse-ld=$$binutils/usr/bin/$(TRIPLE)-ld --gcc-install-dir=$$gcc_dir")
set(CMAKE_C_FLAGS_INIT "\$${_flags}")
set(CMAKE_CXX_FLAGS_INIT "\$${_flags}")
set(CMAKE_EXE_LINKER_FLAGS_INIT "\$${_flags}")
set(CMAKE_FIND_ROOT_PATH "$$sysroot")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
CMAKE
export LD_LIBRARY_PATH="$$binutils/usr/lib/x86_64-linux-gnu$${LD_LIBRARY_PATH:+:$$LD_LIBRARY_PATH}"
export PKG_CONFIG_SYSROOT_DIR="$$sysroot"
export PKG_CONFIG_LIBDIR="$$sysroot/usr/lib/$(TRIPLE)/pkgconfig:$$sysroot/usr/share/pkgconfig"
export PKG_CONFIG_PATH=
host_options=(-DCMAKE_TOOLCHAIN_FILE="$$toolchain")
endef

# `apt-get download` fetches a package without installing it, or needing root.
$(fp_binutils):
	@echo "==> fetching the arm64 assembler and linker"
	mkdir -p "$(fp_debs)"
	rm -rf "$@.part"
	if ! ls "$(fp_debs)"/binutils-$(TRIPLE)_*.deb >/dev/null 2>&1; then
	  (cd "$(fp_debs)" && apt-get download binutils-$(TRIPLE))
	fi
	dpkg-deb -x "$$(ls "$(fp_debs)"/binutils-$(TRIPLE)_*.deb | tail -1)" "$@.part"
	mv "$@.part" "$@"

# What flutter-pi links, and everything those packages' headers need in turn.
SYSROOT_PACKAGES := \
  libc6 libc6-dev linux-libc-dev libgcc-s1 gcc-14-base libgcc-14-dev \
  libcrypt1 libcrypt-dev \
  libdrm2 libdrm-dev libgbm1 libgbm-dev \
  libsystemd0 libsystemd-dev \
  libinput10 libinput-dev libevdev2 libevdev-dev libmtdev1t64 libmtdev-dev \
  libwacom9 libwacom-dev libgudev-1.0-0 libgudev-1.0-dev \
  libxkbcommon0 libxkbcommon-dev libudev1 libudev-dev \
  libegl1 libegl-dev libgles2 libgles-dev libgl1 libgl-dev libglx0 libglx-dev \
  libglvnd0 libglvnd-core-dev libglvnd-dev libopengl0 mesa-common-dev \
  libglib2.0-0t64 libglib2.0-dev libffi8 libffi-dev \
  libpcre2-8-0 libpcre2-dev zlib1g zlib1g-dev \
  libcap2 libcap-dev liblzma5 liblzma-dev libzstd1 libzstd-dev \
  libgcrypt20 libgcrypt20-dev libgpg-error0 libgpg-error-dev \
  libselinux1 libselinux1-dev libsepol2 libsepol-dev \
  libmount1 libmount-dev libblkid1 libblkid-dev libuuid1 uuid-dev \
  libxml2 libxml2-dev libicu76

# Downloads land under a temporary name and the sysroot is unpacked beside its
# final path, so an interrupted run is resumed and never taken for a whole one.
# The two symlinks are Debian's merged /usr, which dpkg-deb does not create.
$(fp_sysroot):
	@echo "==> building the Debian $(DEBIAN_SUITE) arm64 sysroot"
	mkdir -p "$(fp_debs)"
	rm -rf "$@.part"
	index="$(fp_debs)/Packages-$(DEBIAN_SUITE)-arm64"
	if [ ! -s "$$index" ]; then
	  curl -fsSL "$(DEBIAN_MIRROR)/dists/$(DEBIAN_SUITE)/main/binary-arm64/Packages.xz" | xz -dc > "$$index.part"
	  mv "$$index.part" "$$index"
	fi
	mkdir "$@.part"
	for package in $(SYSROOT_PACKAGES); do
	  path="$$(awk -v want="$$package" '$$1 == "Package:" { name = $$2 } $$1 == "Filename:" && name == want && !found { print $$2; found = 1 }' "$$index")"
	  [ -n "$$path" ] || { echo "error: Debian $(DEBIAN_SUITE) has no package $$package; was it renamed?" >&2; exit 1; }
	  deb="$(fp_debs)/$${path##*/}"
	  if [ ! -s "$$deb" ]; then
	    curl -fsSL --retry 3 -o "$$deb.part" "$(DEBIAN_MIRROR)/$$path"
	    mv "$$deb.part" "$$deb"
	  fi
	  dpkg-deb -x "$$deb" "$@.part"
	done
	ln -sfn usr/lib "$@.part/lib"
	ln -sfn usr/bin "$@.part/bin"
	mv "$@.part" "$@"

else
linux-release linux-debug pi-release pi3-release pi4-release pi5-release pi-debug flutter-pi clean-flutter-pi: _on-linux
.PHONY: linux-release linux-debug pi-release pi3-release pi4-release pi5-release pi-debug
endif
