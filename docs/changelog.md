# GorstakOS changelog

Versions follow the [GitHub release tags](https://github.com/Gorstaks/GorstakOS/tags). Dates are the tagged commits’ dates.

## Unreleased

### [Live session](https://github.com/Gorstaks/GorstakOS/commit/8f22b7a)

- Restored the 0.0.1 live login command so labwc selects its renderer with default settings.
- Limited update notifications to installed sessions.
- Added a check that skips the GorstakOS firmware updater when it detects the Arch ISO runtime directory.

These changes have not been confirmed to resolve either hardware report below.

### Build and testing

- [Changed the slim ISO build](https://github.com/Gorstaks/GorstakOS/commit/f63b9a5) to use XZ compression with 1 MiB SquashFS blocks and omit most offline documentation. The [first successful build](https://github.com/Gorstaks/GorstakOS/actions/runs/50456766549) measured 1,494,482,944 bytes, down from 1,545,928,704 bytes in 0.0.3. It remains about 494 MB above the 1 GB target.
- Added reports for the largest files and directories. Builds warn when the slim ISO reaches 1 GB.
- [Added a QEMU display check](https://github.com/Gorstaks/GorstakOS/commit/d63142e) that samples the wallpaper gradient before any pointer movement. The check fails if the gradient is missing after 120 seconds. GitHub Actions saves the last screenshot for review.

## [0.0.3](https://github.com/Gorstaks/GorstakOS/compare/v0.0.2...v0.0.3) — 2026-12-19

### Known issues

- On one machine, the live desktop appeared black. Moving the pointer revealed the wallpaper along its path.
- On the same machine, the keyboard stopped working after rebooting into Windows. The cause remains unknown.

### Desktop and installation

- Removed the Openbox fallback, standalone Xorg server and xinit. Labwc is the only desktop session. Xwayland remains available for X11 applications.
- Reduced the live image to generic graphics support and a smaller firmware set. The installer detects Intel, AMD and NVIDIA hardware and selects GPU firmware and drivers. Some GPUs may need vendor firmware for display output even in the live session.
- Added a separate installer launcher that prepares bcachefs support on demand.
- Added transfer of applications explicitly installed during the live session. The installer downloads repository packages again, checks for required AUR archives before partitioning and reinstalls Flatpaks when available. Personal files and application settings stay in the live session.

## [0.0.2](https://github.com/Gorstaks/GorstakOS/compare/v0.0.1...v0.0.2) — 2026-12-19

### Installation and maintenance

- Switched Calamares to a network installation using Arch, CachyOS and Chaotic-AUR repositories. Installation requires internet access.
- Added optional software selection for applications including LibreOffice, GIMP, VLC, OBS Studio and Ollama. The default live image omits the second kernel. Installed systems retain the LTS fallback.
- Added desktop update notifications and the `gorstak-doctor` diagnostic tool.
- Moved the snapshot and reboot-required package hooks to the installed system so they no longer run during ISO assembly.

### Build and testing

- Corrected live initramfs generation and ownership of ISO build outputs.
- Added GitHub Actions validation and a QEMU boot check before publication. It checks services, application libraries and installer modules. It does not verify desktop rendering or physical keyboard behavior.
- Added SHA-256 checksums and automatic splitting for release images of 2 GB or larger.

## [0.0.1](https://github.com/Gorstaks/GorstakOS/tree/v0.0.1) — 2026-12-15

- Introduced the Arch-based live ISO with CachyOS kernels and repositories, the labwc desktop, Firefox and a graphical software manager.
- Added the Calamares installer with bcachefs as the default filesystem and an option to install alongside Windows.
- Added automatic system and firmware updates, scheduled reboots and system hardening.
- [Set labwc as the default login session](https://github.com/Gorstaks/GorstakOS/commit/88ed133) and enabled session remembering in tuigreet. Previously, logging in without selecting a session with F3 could return to the greeter. Openbox remained available as an X11 fallback.
- Corrected Ventoy boot support and the installer's KPMcore dependency.
