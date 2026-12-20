# GorstakOS project notes

## Architecture

The build starts with Archiso's releng boot profile. `overlay/packages.base`
and `overlay/packages.extra` define the live image. The build stages a small
configuration overlay for the installed system. Calamares uses CachyOS's
`pacstrap` module to download the target packages listed in
`modules/pacstrap.conf`, then copies the configuration overlay.

The Calamares `netinstall` page reads the local `netinstall.yaml`. Its unchecked
groups are installed by the pacman packages module during the installation.
No AI models or optional applications are bundled. Changing the live package
list does not change the target list automatically.

The live baseline service records installed packages before the desktop starts.
Calamares checks new foreign package archives before partitioning, then installs
new explicit repository packages and retained foreign archives into the target.
Pamac is configured to retain built packages. Flatpak apps, when available,
are reinstalled from their original remotes in the corresponding scope.
Application data and settings are outside this transfer. Missing archives or
unavailable repositories can prevent transfer.

The live image includes system and network firmware and Mesa for generic
graphics. Intel's firmware package also covers non-graphics hardware. During
installation, PCI display devices determine which AMD or NVIDIA firmware
packages are downloaded. The target runs chwd to configure graphics drivers
before rebuilding the initramfs. Native display output on some devices requires
vendor firmware, so generic live graphics support varies by hardware.

The live image retains Firefox, Pamac, Calamares and their Wayland desktop
dependencies. Xwayland supports older applications. The writable live layer
uses RAM. The optional bcachefs installer downloads matching headers, builds
the driver and loads it before launching Calamares. The installed system
includes a separate LTS kernel.

## Audit findings and changes

| Area | Finding and response |
|---|---|
| Package contention | The old timer ran `pacman -Syu` every ten minutes. Updates now check periodically and defer automatic installation while a user session is open. The software launcher starts Pamac immediately and records errors in the user's state directory. |
| First boot | The old hardware setup reinstalled every repository package and could leave a partially migrated configuration. Hardware setup now runs outside the login path and configures graphics without migrating repositories. CPU-specific repository migration is left to an administrator following CachyOS guidance. |
| Reboots | The old timer could reboot at 04:00. New installations do not enable it. Users must reboot to apply kernel and other updates. |
| Recovery | The guarded updater records package inventories, snapshots supported roots and copies the separate boot filesystem without crossing into the EFI mount. Automatic downgrade covers only complete Chromium/Pamac-only changes with exact cached packages. |
| Installation | The old installer copied the live filesystem, including rescue packages. The new installer downloads the target and lets users select optional software. |
| Build size | The live image no longer inherits the full rescue package list. XZ SquashFS compression is inherited from Archiso. The 2 GB goal is measured in CI; actual size depends on upstream packages. |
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

GitHub Actions validates shell syntax, YAML, XML, JSON and update guard logic.
The ISO build checks the Pamac executable and its libraries, excludes optional
live drivers and Xorg desktop packages, and checks Calamares library dependencies.
Before publishing, QEMU boots the
live kernel and initramfs from the ISO and checks NetworkManager, greetd,
Firefox, Pamac and Calamares. The test bypasses the bootloader and does not
perform a disk installation or interact with the graphical applications.
GPU selection has fixture tests. Live-to-target software transfer and hardware
configuration still need an end-to-end installation test on representative
hardware.

Hardware and VM testing remains necessary for UEFI and BIOS, alongside Windows,
encrypted roots, bcachefs and Btrfs, offline failure, optional package selection,
live package installation, NVIDIA/AMD/Intel graphics and recovery after an
interrupted upgrade.
