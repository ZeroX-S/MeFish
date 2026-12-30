# MeFish 2.0 — Nokia N9 MeeGo 1.2 Harmattan Swipe UI/UX Shell for Sailfish OS

A native **Qt 5.6.3 C++ + QML** MeeGo 1.2 Harmattan (**Nokia N9 PR1.3 Swipe UI**) system shell and launcher for **Sailfish OS 5.x**, inspired by and evolved from [Project-AmiiGo](https://github.com/Ezorith/Project-AmiiGo) and calibrated 1:1 against physical **Nokia N9 (`RM-696`)** hardware.

MeFish preserves **100% compatibility** with native Sailfish Silica applications and SailDroid / Wayland Android apps while overlaying Lipstick's home screen, swipe choreography, status indicator menu, notification banners, volume/power HUD, quick launch bar, and lock screen through **non-destructive read-only `mount --bind` overlays** (leaving `/usr` untouched on disk).

---

## Dual-Mode & Modular Shell Architecture

1. **One-Tap Desktop Switcher & Standalone App (`harbour-mefish`)**
   - Open **MeFish 桌面** from the app grid to switch directly between **MeFish Harmattan Desktop** and **Standard Sailfish OS Desktop** with a single tap (or preview standalone mode via `harbour-mefish --demo`).
   - Built-in HWC2 `no-close-hwc` awareness (`mefish-ctl`): switches live via `dconf` with zero compositor restart whenever bind overlays are already active, and safely handles HWC2 devices (such as Google Pixel 3a / `bonito`) when remounting overlays.
2. **Modular Harmattan System Shell (`mefish-ctl`)**
   - Mounts read-only generated overlays from `/var/lib/mefish/lipstick-overlay` onto `/usr/share/lipstick-jolla-home-qt5` via `mefish-lipstick-overlay.service`, with live runtime `dconf` toggles:
     - `/desktop/mefish/lipstick_enabled` — Harmattan 3-Panel Endless Home (`Applications` ↔ `Overview` ↔ `Today`)
     - `/desktop/mefish/shell_swipe` — 1:1 finger-tracking left/right bezel window-to-card minimize, full-width top-edge swipe-down app close, and seamless launch/restore zoom transitions
     - `/desktop/mefish/shell_topmenu` — Authentic Nokia N9 Blanco `sysuid` **Status Indicator Menu**: opens strictly on **single-tap** of the top Status Bar with two-stage `Nemo.Ngf` press+release tactile haptics (`150ms` `0.6` press-dim), presenting an unblurred half-screen `#08090B` panel with 5-segment `#4591FF` volume bar, Sound Profile selector, WLAN/Cellular/Bluetooth controls, MPRIS media strip, and quick toggles
     - `/desktop/mefish/shell_dock` — Authentic compositor-level **Bottom-Edge Quick Launch Bar** (`Phone · Messages · Browser · Camera`): dragging up from the bottom bezel inside any foreground app lifts the live window 1:1 over a pitch-black Quick Launch tray; holding `~300ms` latches the bar open, while a quick flick returns to Home (blocking Jolla's stock bottom drawer)
     - `/desktop/mefish/shell_banners` — Blanco `EventBanner` (`MBanner`) flush top pitch-black notification popups with tap-to-invoke and swipe-to-dismiss
     - `/desktop/mefish/shell_volume` — Harmattan top black `#4591FF` Volume strip & N9 Power Key Dialog (`Lock`, `Silent/Ringing`, `Flight mode`, `Reboot`, `Power off`)
     - `/desktop/mefish/shell_lockscreen` — Harmattan Lock Screen & Low Power Mode OLED Glance (lower-left Nokia Pure Light clock, date/weather, MPRIS & event rows, upward-peek Quick Launch Bar, and 1:1 any-direction swipe-to-unlock with native Sailfish PIN/fingerprint handoff)

---

## Core Highlights

- **Adaptive Display Cutout, Notch & Rounded-Corner Engine (`MeFishConfig` & `StatusBar.qml`)**:
  - Automatically parses Sailfish Silica hardware display metrics (`/desktop/sailfish/silica/cutouts` and `rounded_corners` from vendor `dconf`) to adapt across flat displays, center punch-holes / waterdrops / wide notches, left/right corner punch-holes, and OLED top/bottom corner radii without clipping status indicators or interactive controls.
  - Verified on physical **Xiaomi Redmi Note 12 Turbo (`marble`, center punch-hole)** and **Google Pixel 3a XL (`bonito`, flat OLED)**.
- **Hybrid Mode A Live Multitasking (`SwitcherPanel.qml` & `LipstickBridge.qml`)**:
  - Renders live Wayland application windows (`WindowPixmapItem`) by default (`auto` / `window` / `cover` modes), automatically falling back to Sailfish's native `SAILFISH_COVER_WINDOW` Cover card when minimized surfaces are suspended, and overlays interactive `CoverActionModel` quick action buttons.
  - True **MRU (Most Recently Used)** ordering, headless phantom surface filtering, two-finger pinch switching between **2-column** and **3-column** task grids, and staggered `Close all`.
- **Asynchronous Multi-Threaded System Bus (`MeFishSystem`)**:
  - Dedicated background worker `QThread` with private `libdbus-1` connections (`dbus_threads_init_default()`) for oFono Dual-SIM cellular (`5G`/`4G`/`3.5G`/`3G`/`2G`, roaming, carrier, signal), ConnMan Wi-Fi/Cellular/Bluetooth, UPower battery, `profiled`, `timed-qt5`, MCE display control, and `dconf` settings — zero GUI thread blocking.
- **Launcher, Vector Search & Today PIM (`LauncherPanel.qml`, `SearchOverlay.qml`, `EventsPanel.qml`)**:
  - Authorized `Lipstick.compositor.launcherModel` + `activateWindowFor()` single-instance launching (`sailjail` & booster safe), pull-down 100% vector-antialiased Blanco Search (`N9TextField`), triangular N9 folder drawers, dynamic Calendar day icon (`01..31`), inline MPRIS Now Playing (`Amber.Mpris`), Sailfish Calendar agenda & Alarms, Open-Meteo Weather, `+N` grouped notifications, RSS/Atom feeds, and bilingual `zh_CN` / `en_US` UI.

---

## Build (`aarch64` Sailfish OS 5.x / Qt 5.6.3)

Build inside an `arm64` Linux container with a Sailfish OS Qt 5.6.3 sysroot mounted at `/qt56`:

```bash
container run --rm \
  --mount "type=bind,source=$(pwd),target=/work" \
  --mount "type=bind,source=/path/to/sailfish-qt56-sysroot,target=/qt56" \
  --workdir /work \
  saildroid-dev:ubuntu24-arm64 \
  bash /work/scripts/build-rpm.sh /work
```

Output package: `dist/harbour-mefish-2.0.0-1.aarch64.rpm`.

---

## Installation & Usage on Sailfish OS

```bash
# 1. Install RPM as root
devel-su rpm -Uvh --force /tmp/harbour-mefish-2.0.0-1.aarch64.rpm
rm -f /tmp/harbour-mefish-2.0.0-1.aarch64.rpm

# 2. Enable Harmattan System Shell (or tap "Switch to MeFish Desktop" inside the MeFish app)
devel-su /usr/bin/mefish-ctl enable

# 3. Inspect active bind mounts & module switches
/usr/bin/mefish-ctl status

# 4. Toggle individual shell modules live
/usr/bin/mefish-ctl set topmenu on|off
/usr/bin/mefish-ctl set banners on|off
/usr/bin/mefish-ctl set volume on|off
/usr/bin/mefish-ctl set lockscreen on|off
/usr/bin/mefish-ctl set dock on|off
/usr/bin/mefish-ctl set swipe on|off

# 5. Instant zero-restart switch back to stock Sailfish OS Home
/usr/bin/mefish-ctl disable

# 6. Completely unmount overlays & clean generated cache (rootfs stays 100% stock)
devel-su /usr/bin/mefish-ctl uninstall-hook
```

---

## License & Credits

- Source code is licensed under the [MIT License](LICENSE).
- Inspired by [Project-AmiiGo](https://github.com/Ezorith/Project-AmiiGo). See [assets/NOKIA_PURE_NOTICE.txt](assets/NOKIA_PURE_NOTICE.txt) for historical Nokia MeeGo 1.2 Harmattan / Nokia Pure notices.
