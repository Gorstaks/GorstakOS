# GorstakOS project notes

## Architecture

GorstakOS is bleeding edge: newest packages, built for the CPU, updated as soon
as they are released. The ISO is only a network installer. Nothing that can be
downloaded later is on it.

The build starts with Archiso's releng boot profile. `overlay/packages.base`
and `overlay/packages.extra` define the live image: Calamares, Pamac, Firefox,
network firmware and a bare labwc desktop. The build stages a configuration
overlay for the installed system. Calamares uses CachyOS's `pacstrap` module to
download the target packages listed in `modules/pacstrap.conf`, then copies the
overlay. Changing the live package list does not change the target list.

Before Calamares starts, `gorstak-live-cpu-repos` adds the CachyOS repositories
for x86-64-v3, x86-64-v4 or Zen 4/5 to the live `pacman.conf`. CachyOS's
`pacstrap_calamares` installs with the host `pacman.conf`, so the target is
downloaded optimized, and `gorstak-deploy-overlay` copies the same
configuration to the disk. The script tests the repositories in a temporary
database and keeps the generic ones if they fail.

bcachefs is out of tree. The ISO build compiles `bcachefs-dkms` for the live
kernel inside the build container and copies only `bcachefs.ko` into the image.
The build fails if the kernel in the ISO differs from the one the module was
built for. The installed system gets headers and `bcachefs-dkms` for both
kernels.

The live baseline service records installed packages before the desktop starts.
Calamares checks new foreign package archives before partitioning, then installs
new explicit repository packages and retained foreign archives into the target.
Pamac is configured to retain built packages. Flatpak apps, when available,
are reinstalled from their original remotes in the corresponding scope.
Application data and settings are outside this transfer.

During installation, PCI display devices determine which AMD or NVIDIA firmware
packages are downloaded. The target runs chwd to configure graphics drivers
before rebuilding the initramfs. Intel's firmware package is on the ISO because
it also covers Wi-Fi and Bluetooth.

The live session hides internal disks from udisks
(`99-gorstak-live-hide-internal.rules`) and the installer unmounts anything under
`/run/media` before Calamares starts. Calamares can't shrink a mounted Windows
partition. The rule is not copied to the installed system.

## Audit findings and changes

| Area | Finding and response |
|---|---|
| Updates | 0.0.1 ran `pacman -Syu` every ten minutes. 0.0.2 deferred updates while a user was logged in, so they rarely ran. 0.0.4 checks and installs every ten minutes again, after a snapshot and with the application health check. The software launcher records Pamac errors in the user's state directory. |
| First boot | 0.0.1 reinstalled every package on first boot to switch to CPU-optimized repositories, which could break if interrupted. 0.0.4 selects the repositories before the target is downloaded, so first boot only retries GPU setup if needed. |
| Reboots | The 04:00 reboot timer is enabled. It reboots only when a package hook set the reboot flag, and not if the bcachefs driver is missing for an installed kernel. |
| Recovery | The guarded updater records package inventories, snapshots supported roots and copies the separate boot filesystem without crossing into the EFI mount. Automatic downgrade covers only complete Chromium/Pamac-only changes with exact cached packages. |
| Installation | The installer downloads the target. There is no optional software page; software installed in the live session is transferred. |
| Build size | The live image carries no rescue tools, audio, Bluetooth, extra fonts, headers or second kernel. CI measures the size and splits images of 2 GB or more. |
| Diagnostics | `gorstak-doctor` reports package activity, Pamac logs, maintenance logs and available crash summaries. Review output for private information before sharing. |

The reported Chromium crash has not been reproduced. Updates and package locks
are plausible contributors. An extension, graphics driver, profile problem or
another cause remains possible. The health check resolves libraries without
launching Chromium or testing extensions.

## Recovery boundaries

The updater cannot guarantee recovery after power loss, a failed kernel build,
a corrupted package database or a boot failure. It does not automatically
replace a mounted root filesystem. Bcachefs snapshots are read-only and Btrfs
snapshots depend on the installed Snapper layout. A separate `/boot` and EFI
partition need independent recovery planning. The updater does not back up
EFI contents. Keep external backups and a bootable recovery medium.

If a guarded upgrade fails, inspect the journal and the newest directory under
`/var/lib/gorstak/recovery/`. Check `/var/log/pacman.log` and `dkms status`
before rebooting. Do not downgrade core libraries or remove a package lock
without confirming no transaction is running. Boot the LTS kernel or live
medium if the primary kernel fails.

Firmware updates are separate from package rollback. The existing firmware
timer can flash supported devices and stage updates for a later reboot.
Firmware recovery depends on the device vendor.

## Existing installations

ISO overlay changes are not delivered to existing installations by pacman.
Before replacing old maintenance scripts, disable the old timers with
`sudo systemctl disable --now gorstak-update.timer gorstak-reboot.timer`.
Check `systemctl status gorstak-update.service gorstak-hwsetup.service` and
allow any running package transaction to finish. Do not interrupt pacman.
Disable the old hardware service with
`sudo systemctl disable gorstak-hwsetup.service` if it is still enabled.
Use a fresh installation or carefully deploy the new overlay and service
configuration after making a backup. The new timer requires the new scripts
and `pacman-contrib`.

## Validation

CI has two workflows. **Build & Test** (`build-test.yml`) runs on every push
and pull request, cancels outdated runs, and has three stages, each gated on
the previous one:

1. `validate`: shell syntax, YAML, XML, JSON, the package and installer policy
   tests in `tests/test_configuration.py`, update guard and GPU firmware tests.
   It also fails if `docs/changelog.md` has no section for `VERSION`.
2. `build-iso`: builds the ISO in an Arch container. The build checks the
   bcachefs module, Pamac and Calamares libraries, and that headers, DKMS and
   Xorg stay off the ISO. The job fails if the ISO reaches 2 GB.
3. `boot-smoke`: QEMU boots the live kernel and initramfs from that ISO and
   checks NetworkManager, greetd, Firefox, Pamac, Calamares, bcachefs,
   os-prober, ntfsresize and the wallpaper.

**Release** (`release.yml`) runs after a successful Build & Test push on
`main`. It publishes the ISO artifact from that run, so the published bytes are
the ones that booted. It skips versions that are already released, uses the
changelog section as release notes, and verifies the uploaded size and digest.

The boot test bypasses the bootloader and does not perform a disk installation
or interact with the graphical applications.
GPU selection has fixture tests. Live-to-target software transfer and hardware
configuration still need an end-to-end installation test on representative
hardware.

Hardware and VM testing remains necessary for UEFI and BIOS, alongside Windows,
encrypted roots, bcachefs and Btrfs, offline failure, CPU-optimized repositories,
live package installation, NVIDIA/AMD/Intel graphics and recovery after an
interrupted upgrade.
