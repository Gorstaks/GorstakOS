---
inclusion: always
---

# GorstakOS: owner's requirements

These are the project owner's explicit wishes. Follow them in every change. If a change would go against
one, stop and ask first.

## Identity

- GorstakOS is a **bleeding-edge** Arch Linux based distro in the spirit of Intel's Clear Linux, tuned for
  all hardware (Intel, AMD, NVIDIA). It is not a generic, conservative desktop distro.
- Newest kernels, drivers and packages, installed as soon as they are released. Performance first.
- README and docs must describe it as bleeding edge. Do not tone that down.

## The ISO is a network installer only

- The ISO carries only what the installer needs: Calamares, Add/Remove Software (Pamac), Firefox, system
  tools, network firmware and a bare desktop to run them.
- Everything that doesn't need to be on the ISO and can be downloaded later must be downloaded during
  installation (`overlay/airootfs/usr/share/gorstak-installer/modules/pacstrap.conf`), not shipped on the ISO.
- Keep the ISO as small as possible; it must stay under 2 GB. Before adding a package to
  `overlay/packages.base` or `overlay/packages.extra`, check whether it can go into the target list instead.
- A 50 MB netboot ISO was discussed. It would need wired ethernet and downloading the live system at every
  boot. Not chosen for 0.0.4; ask before pursuing it.

## The installed system gets every boost

- All the 0.0.1 performance features, downloaded during installation: `linux-cachyos` with
  `linux-cachyos-lts` as a fallback, headers, sched_ext/scx, cachyos-settings, ananicy-cpp, gamemode,
  power-profiles-daemon, irqbalance, thermald, zram, CPU-optimized CachyOS repositories (x86-64-v3, v4,
  Zen 4/5), chwd GPU drivers, bcachefs as the default root with DKMS.
- Security stack: ufw, AppArmor, sysctl hardening, fwupd, sbctl, arch-audit, kernel-modules-hook.
- Drivers and firmware for the GPU and all other hardware are detected and downloaded during installation.
- Updates install every 10 minutes and the system reboots at 04:00 when an update needs it. Keep the
  snapshot and health-check safety nets, but don't make updates wait or skip.

## Installation

- **Install alongside Windows** and **Erase disk** (GorstakOS alone) must both work. Never break dual boot.
- Software the user installs in the live session is installed on the disk too.
- Windows drives must not appear in the live session's file manager.

## Do not add

- No unrequested applications or services. No Samba, network shares, optional-software pickers, AI tools,
  office suites or media apps preinstalled or offered by the installer. Users install what they want with
  Add/Remove Software.
- No "safer" defaults that remove bleeding-edge behaviour (deferring updates, disabling reboots, generic
  x86-64 packages, dropping bcachefs) unless the owner asks.

## Working on the repo

- Record every change in `docs/changelog.md`, written for a reader who wasn't there.
- Scripts in `overlay/` and `build.sh` must keep LF line endings (`.gitattributes`).
- Docker isn't installed on the owner's Windows machine. ISO builds and QEMU boot tests run in GitHub
  Actions: `build-test.yml` (validate, build ISO, boot smoke test, in that order) on every push, then
  `release.yml` publishes the tested ISO when `VERSION` has no release yet. CI follows the same pattern as
  the owner's Gnyida repository.
- To release: bump `VERSION`, update the version in `branding.desc` and README ("Preview x.y.z"), add a
  `## [x.y.z]` section to `docs/changelog.md`, push to `main`.
- `.kiro/steering` is not readable from the shell. Don't run Git commands that rewrite the working tree
  (checkout, merge, reset --hard); push with `git push origin <branch>:main` instead.
