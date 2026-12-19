# GorstakOS

An Arch-based rolling desktop with CachyOS kernels, a lightweight labwc session,
Firefox, Add/Remove Software and a Calamares network installer.

**Preview 0.0.3.** Test installation and recovery in a VM and back up your data
before installing on hardware.

## Live session

Boot the ISO to use Firefox, install applications with **Add/Remove Software**,
or start **Install GorstakOS**. Changes made to the live session are temporary
and normally disappear on reboot. The writable live layer uses RAM, so large
downloads can exhaust it. Install to disk for persistent use.

The installer also transfers applications explicitly installed in the live
session with Add/Remove Software. Repository packages are downloaded again.
Pamac retains built AUR packages for transfer. If a required archive is missing,
the installer checks for it before partitioning. Flatpak applications are
reinstalled from their original remotes when Flatpak is available. Application
settings and personal files are not transferred.

Labwc is the only desktop session. Xwayland supports older X11 applications
inside the Wayland desktop.

For bcachefs installation, choose **Install GorstakOS with bcachefs**.
This downloads kernel headers, the bcachefs driver and tools on demand.
The preparation may update live-session packages. It stops if matching kernel
headers are unavailable. The standard installer needs no live DKMS driver.

## Network installation

Connect to the internet before starting Calamares. The installer downloads the
target system from Arch, CachyOS and Chaotic-AUR repositories. It does not copy
the live desktop onto the disk. Live application selections are transferred
separately. In **Optional software**, select any of VLC,
GIMP, Chromium, LibreOffice, OBS Studio, Ollama or llama.cpp. All are unchecked
by default. Optional Ollama GPU packages can be large and require compatible
hardware and drivers. AI model files are downloaded separately.

The base installation includes the desktop, Firefox, Pamac and system tools.
The installed system also includes the LTS kernel as a fallback. Network
availability and current repository packages are required throughout installation.

The live image includes system and network firmware, Mesa and generic graphics
support. During installation, hardware detection selects GPU firmware and
configures the appropriate Intel, AMD or NVIDIA drivers with chwd. Intel's
firmware package also contains non-graphics firmware and is included live.
Some GPUs require vendor firmware even for native display output.

## Updates and recovery

- The installed system checks for updates periodically. Automatic upgrades run
  only when no user session is open and a root snapshot can be created.
- Open Add/Remove Software to manage packages, or run `sudo gorstak-update`
  for a full upgrade with recovery checks.
- The updater saves package inventories and a copy of `/boot` under
  `/var/lib/gorstak/recovery/` when it can create a root snapshot. The EFI
  partition is excluded. Review and remove old recovery directories as needed.
- Automatic downgrade is limited to complete, application-only Chromium/Pamac
  upgrades with exact old packages in the local cache. It checks executable
  library resolution. It cannot detect every GUI or extension crash.
- System-wide failures, incomplete transactions, missing cached packages and
  boot failures require manual recovery. Snapshots are not a complete backup,
  and there is no automatic root or firmware rollback.
- The system no longer schedules automatic reboots. Firmware updates remain
  separately automated through fwupd and may require a reboot. Firmware flashing
  cannot be rolled back by filesystem snapshots.

Run `gorstak-doctor` in a terminal to collect read-only diagnostics. Review
its output before sharing. For a Chromium crash, try a separate temporary
profile with `chromium --user-data-dir="$(mktemp -d)" --disable-extensions`.
This leaves the existing profile untouched.

Existing 0.0.1 installations do not automatically receive these ISO overlay
changes. See [project notes](docs/PROJECT.md) for safe migration and recovery
limitations.

## Build

On Windows, run `build.ps1` with Docker Desktop using its Linux backend.
On Linux, build in a privileged Arch Linux container:

```sh
docker run --rm --privileged -v "$PWD:/work" archlinux:latest bash /work/build.sh
```

The ISO is written to a timestamped directory under `out/`. The default live
edition omits rescue tools and the second kernel. Set `GORSTAK_EDITION=full`
inside the container to include the LTS kernel in the live image too.

The [ISO workflow](.github/workflows/build-iso.yml) runs when the version,
build configuration, overlay or tests change on main. It can also be started
manually from Actions. Manual runs publish only when requested. An existing
release is never overwritten. The workflow boots the live system in QEMU
before publishing and checks the login service, networking, application
libraries and installer modules. The workflow
reports the actual ISO size and splits downloads if the image reaches 2 GB.
To reassemble split files, concatenate the numbered parts in order and verify
the published SHA-256 checksum.

See [project notes](docs/PROJECT.md) for architecture, audit findings and test
coverage.
