# GorstakOS changelog

Every change since the first release, newest first. Versions match the
[GitHub release tags](https://github.com/Gorstaks/GorstakOS/tags).

Each release has three parts: what you get, what was removed, and what was fixed. Changes that were later
undone are marked as such in the release that undid them.

## [0.0.4](https://github.com/Gorstaks/GorstakOS/compare/v0.0.3...v0.0.4)

GorstakOS is bleeding edge again. 0.0.2 and 0.0.3 had turned it into a cautious, generic distro: updates
waited until nobody was logged in, nightly reboots were off, packages were generic x86-64 builds, and the
installer offered a list of extra applications. 0.0.4 keeps the useful work from those releases (network
installer, GPU detection, live software transfer, update snapshots, CI tests) and brings back the 0.0.1
behaviour.

### The ISO is just a network installer

The ISO carries only what the installer needs: Calamares, Add/Remove Software, Firefox, networking and a bare
desktop to run them. Everything that can be downloaded later is now downloaded during installation.

Moved off the ISO (still installed on the disk):
- Audio: PipeWire, WirePlumber, the volume mixer, and SOF and Cirrus audio firmware.
- Bluetooth: BlueZ and the Bluetooth manager.
- Fonts and icons: Noto fonts, Noto emoji and the Papirus icon theme. The live session uses DejaVu and the
  default icons.
- Screen locking, idle handling, screenshot tools, brightness and media key tools.
- `pacman-contrib`, AMD (non-GPU) and TI firmware.

The ISO keeps network firmware for Wi-Fi and Ethernet (Intel, Realtek, MediaTek, Broadcom, Atheros and others)
so it can get online.

Removed live services for packages that are not on the ISO (ananicy-cpp, scx, power-profiles-daemon,
irqbalance, ufw, AppArmor, firmware refresh and Bluetooth). They are installed and enabled on the disk.

### Packages built for your CPU

- Before Calamares starts, the new `gorstak-live-cpu-repos` script detects whether the CPU supports
  x86-64-v3, x86-64-v4 or AMD Zen 4/5. It adds the matching CachyOS optimized repositories, so the whole
  system is downloaded as optimized builds from the first package on.
- The script tests the repositories first and falls back to generic packages if they can't be used.
- 0.0.1 did this on first boot by reinstalling every package, which could break the system if interrupted.
  0.0.2 dropped it entirely. Doing it during installation avoids both problems.

### Installed system: 0.0.1 features restored

- **bcachefs everywhere:** kernel headers for both kernels, `bcachefs-dkms` and `bcachefs-tools` are part of
  every installation again. The installer checks that the driver was built for both kernels and rebuilds it
  if needed.
- **Updates every 10 minutes**, also while you are logged in. 0.0.2 and 0.0.3 checked four times a day and
  installed only when nobody was logged in, which on a desktop meant almost never. The snapshot and
  application health checks added in 0.0.2 still run before and after every update.
- **04:00 reboot** when an update needs it (kernel, drivers, firmware, systemd, glibc, OpenSSL), with a
  5-minute warning. It still refuses to reboot if the bcachefs driver didn't build for the new kernel.
- **zram swap:** `zram-generator` is installed again. 0.0.3 shipped its configuration without the package.
- `inotify-tools` for Btrfs snapshot boot entries (grub-btrfsd), and the network connection editor.
- Services enabled again: `linux-modules-cleanup` (keeps the running kernel's modules usable after a kernel
  update) and `fwupd-refresh.timer`.

### Installer

- **Install alongside Windows should work again.** The cause has not been confirmed on hardware. The most
  likely one: 0.0.3 removed the bcachefs tools and driver from the ISO but kept bcachefs as the default
  filesystem, so Calamares couldn't create the default root. The ISO now carries a prebuilt bcachefs module
  for the live kernel (built during the ISO build, without headers or a compiler on the ISO) and
  `bcachefs-tools`.
- Internal drives, including Windows partitions, are hidden from the live file manager, and any mounted ones
  are unmounted before Calamares starts. Calamares can't shrink a mounted partition. This also stops Windows
  drives from showing up in the live session.
- Removed the **Optional software** page (VLC, GIMP, Chromium, LibreOffice, OBS Studio, Ollama with CUDA and
  ROCm, llama.cpp). Install what you want from Add/Remove Software in the live session; it is transferred
  to the disk.
- Removed the separate **Install GorstakOS with bcachefs** launcher. One installer handles every filesystem.

### Fixes

- Restored all 23 `gorstak-*` scripts (installer, updater, snapshots, hardware setup and others). A commit on
  `main` after 0.0.3 had deleted them, so an ISO built from `main` would not have worked.
- The firmware updater skips the live session again. This check had been lost with the deleted scripts.
- Restored the 0.0.1 live login command, so labwc picks its renderer with default settings.
- Update notifications only run in installed sessions.
- Not Samba: the 0.0.3 ISO contains no Samba, `smbclient` or `cifs-utils`. Windows drives were visible through
  the normal disk tools (`udisks2`, `gvfs`), which 0.0.1 also had.

### Build and tests

- New CI in two workflows, modelled on Gnyida's. **Build & Test** runs on every push and pull request:
  configuration tests, then the ISO build, then a QEMU boot of that ISO, each stage only after the previous
  one passed. **Release** runs after a successful Build & Test on `main` and publishes the exact ISO that
  booted, instead of building a new one. It skips versions that are already released, uses this changelog as
  release notes and verifies the uploaded files. Replaces `validate.yml` and `build-iso.yml`, which never
  published automatically and only built on a leftover test branch.
- The build fails if the ISO reaches 2 GB, instead of splitting it into parts.
- The ISO build compiles the bcachefs module for the live kernel in the build container. It fails if the
  kernel in the ISO doesn't match the module.
- The live boot test in QEMU also checks that bcachefs loads and that `os-prober` and `ntfsresize` are present.
- New tests check that the performance stack is in the installed system, that the CPU repository step runs
  before Calamares, and that the dual-boot requirements are on the ISO.
- Kept from the unreleased work after 0.0.3: XZ compression with 1 MiB SquashFS blocks, no offline
  documentation in the ISO, reports of the largest files, and a QEMU check that the wallpaper is drawn. That
  build measured 1,494,482,944 bytes; 0.0.4 should be smaller. CI reports the actual size.

### Known issues

- Not yet confirmed on hardware: install alongside Windows, the CPU-optimized repositories and the 0.0.4 ISO
  size.
- Still open from 0.0.3: on one machine the live desktop stayed black until the pointer moved, and the
  keyboard stopped working after rebooting into Windows.

## [0.0.3](https://github.com/Gorstaks/GorstakOS/compare/v0.0.2...v0.0.3) — 2026-12-19

### Changes

- Removed the Openbox fallback session, the standalone Xorg server and xinit. labwc is the only desktop.
  Xwayland remains for X11 applications.
- Reduced the live image to generic graphics and a smaller firmware set. The installer detects Intel, AMD and
  NVIDIA GPUs and downloads their firmware and drivers.
- Added a separate installer launcher that downloaded bcachefs support on demand. Removed in 0.0.4.
- Removed the bcachefs driver, tools and kernel headers from the live image and from the installed-system
  package list. Undone in 0.0.4.
- Added transfer of applications installed in the live session. Repository packages are downloaded again, AUR
  packages are checked before partitioning, and Flatpaks are reinstalled. Personal files and settings stay in
  the live session.

### Known issues

- On one machine, the live desktop appeared black. Moving the pointer revealed the wallpaper along its path.
- On the same machine, the keyboard stopped working after rebooting into Windows.

## [0.0.2](https://github.com/Gorstaks/GorstakOS/compare/v0.0.1...v0.0.2) — 2026-12-19

### Installation

- Switched Calamares from copying the live system to a network installation from the Arch, CachyOS and
  Chaotic-AUR repositories. Installation requires internet.
- Added an optional software page (LibreOffice, GIMP, VLC, OBS Studio, Chromium, Ollama, llama.cpp). Removed in
  0.0.4.
- The live image no longer includes the LTS kernel. Installed systems keep it as a fallback.

### Updates and maintenance

- Added a guarded updater. It records package lists, takes a snapshot, checks that applications can load
  their libraries after the update, and can roll back Chromium and Pamac.
- Changed update checks from every 10 minutes to four times a day, installing only when nobody is logged in.
  Undone in 0.0.4.
- Disabled the 04:00 reboot timer on new installations. Undone in 0.0.4.
- Stopped switching to CPU-optimized repositories on first boot. 0.0.4 does it during installation instead.
- First-boot hardware setup runs from a timer outside the login path.
- Added desktop update notifications and the `gorstak-doctor` diagnostic tool.
- Moved the snapshot and reboot-required package hooks to the installed system, so they no longer run while
  the ISO is built.

### Build and testing

- Fixed live initramfs generation and ownership of ISO build outputs.
- Added GitHub Actions validation and a QEMU boot test before publishing. It checks services, application
  libraries and installer modules.
- Added SHA-256 checksums and automatic splitting of images of 2 GB or more.

## [0.0.1](https://github.com/Gorstaks/GorstakOS/tree/v0.0.1) — 2026-12-15

First release.

- Arch Linux based live ISO with the CachyOS kernel (`linux-cachyos`) and the CachyOS and Chaotic-AUR
  repositories. `linux-cachyos-lts` as a fallback kernel.
- CachyOS tuning: sched_ext schedulers, ananicy-cpp, gamemode, power-profiles-daemon, irqbalance, thermald.
- On first boot, switched to the CachyOS repositories built for the CPU (x86-64-v3, x86-64-v4 or Zen 4/5) and
  installed GPU drivers with `chwd`.
- Calamares installer that copied the live system to disk, with **Install alongside** Windows (GRUB and
  os-prober), bcachefs as the default root filesystem and a separate ext4 `/boot`. Btrfs, ext4 and XFS
  optional.
- bcachefs driver built with DKMS for both kernels, and a snapshot before every package transaction.
- Updates every 10 minutes, a 04:00 reboot when needed, and automatic firmware updates via fwupd.
- Security: ufw firewall, AppArmor and other security modules, sysctl hardening, locked root login,
  `arch-audit`, `sbctl`.
- labwc desktop with Openbox as an X11 fallback, a start menu, taskbar, tray applets, notifications, screen
  lock, screenshots, multi-monitor settings and media keys.
- Only Firefox preinstalled. Add/Remove Software (Pamac) with the repositories, the AUR and Flatpak.
- Fixes before the tag: labwc as the default login session (logging in without choosing a session started
  nothing), Ventoy boot support (find the boot medium by label), and the installer's KPMcore library
  dependency.
