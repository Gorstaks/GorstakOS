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
- Graphical installer: Calamares.
- Name: GorstakOS (user's choice).

## Decisions made
| Topic | Decision | Reason |
|---|---|---|
| Base | Arch Linux (`archiso`, `releng` profile + overlay) | Community-governed, rolling, closest to upstream. Fedora (IBM/Red Hat), Ubuntu (Canonical), openSUSE (SUSE) rejected for corporate ties. |
| Desktop | labwc (Wayland) default, Openbox (X11) fallback session | Lowest overhead. X11 works better on very old GPUs. KDE/GNOME rejected as too heavy. |
| Login | greetd + tuigreet (live ISO auto-logs into labwc as `live`) | Much lighter than SDDM/GDM. |
| Filesystem | Btrfs + zstd + snapper/snap-pac snapshots by default | Mature, makes safe auto-update rollback possible. |
| bcachefs | Optional, not default | Removed from mainline kernel in 6.17, now an out-of-tree DKMS module. A failed rebuild on a kernel update with auto-updates could leave root unmountable. Note: "bcache" (SSD cache for HDD) is a different, older thing. |
| Auto-update | systemd timer, `pacman -Syu --noconfirm` every 10 min | Always a full upgrade, never partial. Snapshots before/after via snap-pac. Not enabled on the live ISO. |
| Packages | Repo order: `[cachyos]` > Arch `[core]`/`[extra]`/`[multilib]` > `[chaotic-aur]` | User wants "Windows Canary": every bleeding-edge boost. CachyOS gives LTO/PGO builds and CPU-optimized repos (successor to Clear Linux's approach; Clear Linux was discontinued July 2025). Chaotic-AUR gives prebuilt AUR packages (e.g. `paru`). Trade-off accepted by user: trusting two extra community build farms. |
| CPU-optimized repos | Installed system only, via `gorstak-hwsetup` (first boot) | Picks `cachyos-v3`, `-v4` or `-znver4` from the CPU, then reinstalls all packages. The ISO stays generic x86-64 so it boots on any CPU. |
| Kernel | `linux-cachyos` | Boot configs are rewritten by `build.sh` to `vmlinuz-linux-cachyos` / `initramfs-linux-cachyos.img`. `linux-cachyos-rc` (release candidates) exists if an even more bleeding-edge kernel is wanted. |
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

| Boot | Live ISO: BIOS/MBR (syslinux), UEFI x64 and IA32 (systemd-boot). No Secure Boot on the live ISO. | archiso defaults. A Microsoft-signed shim isn't shipped by Arch/CachyOS for live media. |
| SSH | `sshd` (enabled by releng) is disabled | A desktop shouldn't listen on the network by default. |
| Publishing | GitHub `Gorstaks/GorstaksOS`; ISOs as GitHub Releases (not committed; `out/` is gitignored) | |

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
- `overlay/skel/`: default user config (labwc autostart, keybinds).
- Line endings must stay LF for everything under `overlay/` and the `.sh` files (`build.sh` also strips CR).

## Status
- [x] Scaffold written.
- [x] Docker Desktop (WSL2) installed on a fresh Windows install.
- [x] First ISO build succeeded (stock Arch kernel, official repos only, 2026-12-15, 1.5 GB).
- [x] Build with CachyOS + Chaotic-AUR repos, linux-cachyos, hardening, auto-reboot and auto-firmware succeeded.
- [x] Release 0.0.1 published on GitHub (live ISO only, untested on hardware, no installer yet).
- [ ] ISO booted in a VM and verified by the user.

## Next steps
1. User boots the ISO in a VM and reports problems.
2. Calamares: CachyOS ships prebuilt builds (`cachyos-calamares-qt6-*`). Configure it with:
   Btrfs default layout with snapper subvolumes, bootloader (systemd-boot or Limine, UKI, Secure Boot via `sbctl`),
   post-install steps: copy `/etc/greetd/config.installed.toml` over `config.toml`, enable
   `gorstak-update.timer`, `gorstak-reboot.timer`, `gorstak-firmware-update.timer` and `gorstak-hwsetup.service`, remove the `live` user and its sudoers file, create the snapper `root` config.
   Also add `lsm=landlock,lockdown,yama,integrity,apparmor,bpf` to the installed boot entry, mount the ESP for fwupd,
   offer full-disk encryption (LUKS2 + TPM2 unlock) and Secure Boot key enrollment (`sbctl enroll-keys --microsoft`, opt-in).
3. Rollback boot entries (`limine-snapper-sync` or `grub-btrfs`).
4. Optional installer choices: bcachefs, bcache.
5. Set up our own package repo, with package signing and reproducibility checks for "no backdoors".

## Known risks and open points
- Instant auto-updates will occasionally break a rolling distro. The snapshot/rollback path must work before this is shipped to anyone.
- Automatic firmware flashing can brick a board on power loss (user accepted the risk).
- Build log shows a harmless keyring error in mkarchiso's "list installed packages" step (runs after packages are installed; the ISO initializes its own keyring at boot).
- Nothing has been booted yet. Expect first-boot fixes.
