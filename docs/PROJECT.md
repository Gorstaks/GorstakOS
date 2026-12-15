# GorstakOS: project notes

## Goal
A Linux distro built on a trusted, independent base, with everything modern enabled by default.
The only intended difference from the base distro is that GorstakOS ships bleeding-edge
technology as the default and installs every update automatically (like Windows Insider Canary).

## Requirements from the user
- Trusted base: no backdoors, no ties to big companies. Don't reinvent the base.
- Bleeding edge by default: latest kernel, latest hardware support, latest/best filesystem.
- Fastest possible desktop. Apps must open instantly, even on ancient hardware, and use
  special hardware features when present. Looks are secondary.
- Updates install automatically as soon as they are available.
- Graphical installer: Calamares, including installing next to Windows.
- Like Intel's Clear Linux, but with speed-ups for all hardware (Intel, AMD, NVIDIA), and security patches installed immediately.
- Ships only Firefox, a software installer app, system configuration and convenience tools. No other preinstalled apps;
  users install whatever they want.
- Fast on any hardware.
- Name: GorstakOS (user's choice).

## Decisions made
| Topic | Decision | Reason |
|---|---|---|
| Base | Arch Linux (`archiso`, `releng` profile + overlay) | Community-governed, rolling, closest to upstream. Fedora (IBM/Red Hat), Ubuntu (Canonical), openSUSE (SUSE) rejected for corporate ties. |
| Desktop | labwc (Wayland) default, Openbox (X11) fallback session | Lowest overhead. X11 works better on very old GPUs. KDE/GNOME rejected as too heavy. |
| Login | greetd + tuigreet (live ISO auto-logs into labwc as `live`). tuigreet runs with `--cmd labwc --remember-session`. | Much lighter than SDDM/GDM. Without `--cmd`, logging in without picking a session (F3) started nothing and returned to the prompt, which looked like a rejected password. |
| Filesystem | **bcachefs** root (default, user wants bleeding edge), separate ext4 `/boot` (2 GiB), ESP at `/boot/efi`. Btrfs/ext4/XFS selectable in the installer. | GRUB can't read bcachefs, so kernels live on ext4 `/boot`. Same layout is used for "Install alongside" Windows (Calamares applies `partitionLayout` there too). |
| bcachefs driver | `bcachefs-dkms` (out-of-tree since 6.18) for `linux-cachyos` and `linux-cachyos-lts` | Risk: a failed DKMS build on a kernel update leaves root unmountable. Mitigations: `build.sh` fails if the driver is missing; `gorstak-reboot` retries `dkms autoinstall` and refuses to auto-reboot without the driver; LTS kernel as GRUB fallback entry. Snapshots: `gorstak-snapshot` (pacman PreTransaction hook) makes read-only `bcachefs subvolume snapshot`s in `/.snapshots`, keeps 10. Rollback is manual (copy files back); no boot-into-snapshot yet. |
| Auto-update | systemd timer, `pacman -Syu --noconfirm` every 10 min | Always a full upgrade, never partial. Snapshot first (bcachefs: `gorstak-snapshot` hook; Btrfs: snap-pac). Not enabled on the live ISO. |
| Packages | Repo order: `[cachyos]` > Arch `[core]`/`[extra]`/`[multilib]` > `[chaotic-aur]` | User wants "Windows Canary": every bleeding-edge boost. CachyOS gives LTO/PGO builds and CPU-optimized repos (successor to Clear Linux's approach; Clear Linux was discontinued July 2025). Chaotic-AUR gives prebuilt AUR packages (e.g. `paru`). Trade-off accepted by user: trusting two extra community build farms. |
| CPU-optimized repos | Installed system only, via `gorstak-hwsetup` (first boot) | Picks `cachyos-v3`, `-v4` or `-znver4` from the CPU, then reinstalls all packages. The ISO stays generic x86-64 so it boots on any CPU. |
| Kernel | `linux-cachyos` + `linux-cachyos-lts` (fallback, GRUB "Advanced options") | Boot configs are rewritten by `build.sh` to `vmlinuz-linux-cachyos` / `initramfs-linux-cachyos.img`. `linux-cachyos-rc` (release candidates) exists if an even more bleeding-edge kernel is wanted. |
| Scheduler | `scx_loader` with `scx_cosmos` (sched_ext), config in `/etc/scx_loader/config.toml` | Userspace-loadable CPU schedulers; switch with `scx-manager` or `scxctl`. |
| Tuning | `cachyos-settings`, `ananicy-cpp` + `cachyos-ananicy-rules`, `gamemode`, `power-profiles-daemon`, `irqbalance`, `thermald` (Intel only, enabled by `gorstak-hwsetup`) | CachyOS's sysctl/udev/IO-scheduler tuning. |
| Kernel channel | Stable `linux-cachyos`, not `-rc` | User wants security fixes as soon as they ship, which stable point releases deliver. Release candidates rejected. |
| GPU driver channel | Latest stable Mesa (Arch/CachyOS) and NVIDIA (chwd), not `mesa-git` | User choice: latest stable, not daily builds. |
| Browser | Firefox with hardware video decoding (VA-API) on by default via `/etc/firefox/policies/policies.json` | |
| Secure Boot | `sbctl` included; key creation/enrollment is an installer step | Auto-enrolling keys without the user's consent can lock some machines out of firmware; needs `--microsoft` and an opt-in. |
| AI/compute SDKs | Not included | User choice. |
| Security goal | "Canary for security": patches land fast, take effect, and the system is hardened meanwhile | User requirement. |
| Firewall | `ufw` on, incoming blocked, outgoing allowed (`/etc/ufw/ufw.conf`) | |
| MAC | AppArmor via `lsm=landlock,lockdown,yama,integrity,apparmor,bpf` (added to ISO boot entries by `build.sh`; installer must add it to the installed boot entry) | Built into linux-cachyos but not in its default LSM list. |
| Sysctl hardening | `/etc/sysctl.d/99-gorstak-hardening.conf` | Unprivileged user namespaces kept on (Flatpak/Steam/Chromium sandboxes). |
| Firmware | Automatic: `gorstak-firmware-update.timer` (every 6 h) runs `fwupdmgr update -y` | User chose auto-flash. Risk accepted: power loss during a UEFI flash can brick boards without a backup BIOS. Mitigations: skipped on battery; fwupd's own AC/battery checks; UEFI capsules are staged and applied by the 04:00 auto-reboot. Only devices whose vendor publishes to LVFS get updates (mostly Dell/Lenovo/HP/Framework, SSDs, Thunderbolt, docks, peripherals). Needs the ESP mounted on the installed system. |
| Auto-reboot | Pacman hook `90-gorstak-reboot-required.hook` sets `/run/gorstak/reboot-required` when kernel, firmware, microcode, NVIDIA, Mesa, systemd, glibc, OpenSSL or D-Bus change. `gorstak-reboot.timer` at 04:00 warns users and reboots 5 min later if the flag is set and pacman isn't running. | User chose automatic reboots (Windows Canary behavior) so security fixes take effect. Not `Persistent`, so a PC that was off at 04:00 isn't rebooted on power-on. |
| Kernel updates | `kernel-modules-hook` keeps the running kernel's modules after an auto-update | Without it, Arch deletes them and USB/Wi-Fi/etc. can stop loading until reboot. |
| CVE check | `arch-audit` | |
| Chaotic-AUR risk | Its packages come from the AUR (human-reviewed diffs, but less vetting than Arch/CachyOS) | Only packages the user explicitly installs from it are affected. |
| GPU drivers | Live ISO: Mesa (Intel/AMD) + nouveau/NVK (NVIDIA). Installed: `chwd --autoconfigure` | chwd picks nvidia-open (Turing+), nvidia-580xx (Maxwell/Pascal), nvidia-470xx (Kepler) or nouveau. Not on the live ISO because nvidia-utils blacklists nouveau, which would leave pre-Turing cards without a driver. |
| Build | Privileged `archlinux` Docker container | Windows host; `archiso` needs Linux. |
| Installer | `cachyos-calamares` with our own config, offline (copies the live image) | Config in `/usr/share/gorstak-installer`, copied over the CachyOS defaults at launch by `gorstak-installer` (avoids pacman file conflicts). GRUB on BIOS and UEFI, `os-prober` adds Windows. Root locked, user in `wheel`. `cachyos-calamares` links `libkpmcore.so.13`, so `build.sh` pins `kpmcore` 26.08.3 (from the Arch archive, via a build-time local repo) and fails the build if an installer library is missing. |
| Default apps | Firefox only. Pamac (`pamac-aur`: repos, AUR, Flatpak) for everything else | User requirement. The releng rescue tools on the live ISO are removed from the installed system by `gorstak-install-target`. |
| Desktop tools | nwg-menu (start menu), Waybar (taskbar, tray), mako, lxqt-policykit, nm-applet, blueman, pavucontrol, wdisplays (+ saved layout via `wlr-randr`), grim/slurp, swaylock/swayidle, pcmanfm-qt, foot, Papirus icons | Light, Wayland-native. |
| Boot | Live ISO: BIOS/MBR (syslinux), UEFI x64 and IA32 (systemd-boot). No Secure Boot on the live ISO. Boot entries find the medium by label (`archisolabel=GORSTAKOS`), not UUID. | archiso defaults. A Microsoft-signed shim isn't shipped by Arch/CachyOS for live media. Ventoy only exposes the label, so the default UUID search failed there. |
| SSH | `sshd` (enabled by releng) is disabled | A desktop shouldn't listen on the network by default. |
| Publishing | GitHub `Gorstaks/GorstaksOS`; ISOs as GitHub Releases (not committed; `out/` is gitignored), split into 1900 MiB parts (`.iso.001`, `.iso.002`) plus a `.sha256` of the whole ISO | GitHub release files are limited to 2 GiB. |

## Repo layout
- `build.ps1`: starts the Docker container and runs `build.sh`.
- `build.sh`: adds the CachyOS + Chaotic-AUR keys and repos, copies Arch's `releng` profile, swaps
  the kernel to `linux-cachyos`, adds the AppArmor kernel parameter, applies branding and `overlay/`,
  creates service symlinks (Windows can't store symlinks), runs `mkarchiso`. Output goes to `out/`.
- `overlay/packages.extra`: extra packages (inline `#` comments allowed).
- `overlay/airootfs/`: files placed in the ISO root:
  - `usr/local/bin/gorstak-update` + `etc/systemd/system/gorstak-update.{service,timer}`: auto-update every 10 min.
  - `usr/local/bin/gorstak-reboot` + `gorstak-reboot.{service,timer}` + `etc/pacman.d/hooks/90-gorstak-reboot-required.hook`: auto-reboot at 04:00 when needed.
  - `usr/local/bin/gorstak-firmware-update` + `gorstak-firmware-update.{service,timer}`: auto firmware updates.
  - `usr/local/bin/gorstak-hwsetup` + `gorstak-hwsetup.service`: first boot of the installed system; CPU-optimized repos + GPU drivers.
  - `etc/sysctl.d/99-gorstak-hardening.conf`, `etc/ufw/ufw.conf`: security.
  - `etc/scx_loader/config.toml`: sched_ext scheduler.
  - `etc/firefox/policies/policies.json`: browser hardware video decoding.
  - greetd, zram, hostname, live sudoers.
  - `usr/local/bin/gorstak-installer`: starts Calamares; `gorstak-install-target` and `gorstak-install-finish` run inside the installed system.
  - `usr/share/gorstak-installer/`: Calamares settings, module configs and branding (images generated by `build.sh`).
  - `usr/local/bin/gorstak-snapshot` + `etc/pacman.d/hooks/00-gorstak-snapshot.hook`: bcachefs snapshot before every pacman transaction.
  - `usr/local/bin/gorstak-{start-menu,power-menu,lock,screenshot,displays}` and `usr/local/share/applications/`: desktop helpers.
- `overlay/skel/`: default user config for the live user and new users (labwc, Waybar, GTK, pcmanfm-qt).
- Line endings must stay LF for everything under `overlay/` and the `.sh` files (`build.sh` also strips CR).

## Status
- [x] Docker Desktop (WSL2) build on Windows.
- [x] Live ISO with CachyOS + Chaotic-AUR repos, linux-cachyos, hardening, auto-reboot and auto-firmware.
- [x] Live desktop booted in a VM by the user (first build: no wallpaper, tray or power menu; fixed since).
- [x] Calamares installer (erase disk, alongside Windows, manual, encryption), bcachefs default with DKMS driver
      check in `build.sh`, start menu, taskbar, tray applets, pamac, screenshots, display settings, lock screen, media keys.
- [x] 0.0.1 ISO built (2.7 GB). bcachefs driver built for both kernels.
- [x] Installer run next to Windows on real hardware (UEFI, bcachefs). Found and fixed: Ventoy boot (label search),
      Calamares crash (kpmcore pin), login screen with no default session (tuigreet `--cmd labwc`).
- [ ] Login fix verified on hardware with a rebuilt ISO.
- [ ] Live desktop of this build verified in a VM (wallpaper, tray, start menu, pamac).
- [ ] Installer tested in a VM: erase disk, BIOS, Btrfs, encryption.

## Next steps
1. Test the installer in VMs and fix what breaks.
2. Boot-into-snapshot or one-click rollback for bcachefs.
3. Secure Boot with own keys (`sbctl enroll-keys --microsoft`, opt-in), UKI, LUKS2 + TPM2 unlock.
4. Optional: bcachefs multi-device setup in the installer (SSD cache in front of an HDD, the bcachefs successor of bcache).
5. Own package repo with signing and reproducibility checks.
## Known risks and open points
- Instant auto-updates will occasionally break a rolling distro. Snapshots are taken, but bcachefs rollback is manual for now.
- Automatic firmware flashing can brick a board on power loss (user accepted the risk).
- Build log shows a harmless keyring error in mkarchiso's "list installed packages" step (runs after packages are installed; the ISO initializes its own keyring at boot).
- Only "Install alongside" on UEFI has been run (on one PC). Expect fixes for the other modes.
- `gorstak-hwsetup` (first boot) reinstalls every package and rebuilds bcachefs DKMS in the background while the user
  logs in. A reboot or power-off during it left one test install unbootable on the main kernel. It also can't resume:
  if interrupted after adding the `cachyos-v*` repos, the next boot skips the reinstall. Needs fixing (resume marker,
  block shutdown while running, or run it from the installer).
- bcachefs is out-of-tree (DKMS). A failed driver build after a kernel update would leave root unmountable on that kernel; `gorstak-reboot` won't auto-reboot in that case and the LTS kernel is the fallback.
- Pamac and the 10-minute auto-update both use pacman's lock; one waits for the other.
