# GorstakOS

GorstakOS is a preview Linux distribution based on Arch. The network installer downloads packages, drivers and firmware during setup. You get a desktop, Firefox and a software manager. You need a working internet connection and a separate backup of anything on the target disk.

**This system updates itself and can reboot overnight.** An update can break a driver or prevent startup. Firmware changes carry additional risk, and snapshot recovery may require manual work. Try the ISO on a spare machine before trusting it with your only copy of anything.

[Download and try](#download-and-try) · [Installation](#installing) · [Known risks](#known-risks) · [Build process](#building)

## What's in the installed system

**Speed**
- `linux-cachyos` kernel (newest stable, BORE/EEVDF, LTO, sched_ext) with the `scx` CPU schedulers.
  `linux-cachyos-lts` is in the boot menu as a fallback.
- Packages built for your CPU: the installer detects x86-64-v3, x86-64-v4 or AMD Zen 4/5 and installs from
  CachyOS's optimized repositories from the first package on.
- CachyOS system tuning, ananicy-cpp, gamemode, power-profiles-daemon, irqbalance, thermald (Intel only).
- Compressed RAM swap (zram). labwc Wayland desktop with Xwayland for X11 apps.

**Automatic updates**
- Arch Linux (rolling) with the [CachyOS](https://cachyos.org/) and [Chaotic-AUR](https://aur.chaotic.cx/) repos.
- Updates install every 10 minutes, after a snapshot of the system.
- When an update needs a reboot (kernel, drivers, firmware, systemd, glibc, OpenSSL), the system reboots at 04:00
  with a 5-minute warning. It refuses to reboot if the bcachefs driver didn't build for the new kernel.
- Firmware updates (UEFI/BIOS, SSD, Thunderbolt, peripherals) install automatically via fwupd, except on battery.

**Filesystem**
- **bcachefs** root by default (checksums, compression, copy-on-write). A read-only snapshot is taken before
  every update; the last 10 are kept in `/.snapshots`.
- Btrfs, ext4 and XFS can be picked in the installer. On Btrfs, snapper takes the snapshots and GRUB can boot
  into them.

**Hardware**
- The installer detects the GPU and downloads only the firmware and drivers it needs.
- Intel and AMD GPUs: latest Mesa (OpenGL, Vulkan, VA-API).
- NVIDIA: `chwd` installs `nvidia-open` (RTX 20/GTX 16 and newer) or the matching legacy driver.
- Firefox with hardware video decoding on.

**Desktop**
- Taskbar with a start menu, open windows, tray (network, Bluetooth), volume, battery and clock.
- **Add/Remove Software** (Pamac): Arch, CachyOS and Chaotic-AUR packages, the AUR and Flatpak.
- Displays, Sound, Network and Bluetooth settings in the start menu.
- Screenshots, screen lock, notifications, volume/brightness/media keys.

**Security**
- Firewall (ufw) blocks incoming connections. No SSH server running.
- AppArmor, Landlock, Yama and lockdown security modules; kernel and network sysctl hardening.
- Root login is locked; your user gets admin rights through `sudo`.
- `arch-audit` for known CVEs, `sbctl` for Secure Boot with your own keys.

## Boot support

| Mode | Supported |
|---|---|
| Legacy BIOS / MBR | Yes |
| UEFI 64-bit | Yes |
| Secure Boot | No (turn it off to boot the ISO) |

## Download and try

Get the ISO from [Releases](https://github.com/Gorstaks/GorstakOS/releases) and check it against the
`.sha256` file. Write it to a USB stick (Rufus in DD mode, `dd`, or copy it to a Ventoy stick) or boot it in
a VM. The live session logs in automatically as user `live`.

Installing needs an internet connection. Ethernet works out of the box; pick a Wi-Fi network from the tray icon.

## Installing

Click **Install GorstakOS** on the taskbar. The installer offers:
- **Erase disk**: GorstakOS only.
- **Install alongside**: next to Windows. Drag the slider to choose how much space GorstakOS gets.
  A boot menu then lets you pick GorstakOS or Windows at every start.
- **Manual partitioning**, and optional disk encryption.

Disk layout: EFI partition (UEFI only, the Windows one is reused when installing alongside), a 2 GiB ext4
`/boot` (the boot loader can't read bcachefs), and the root filesystem in the rest. At least 20 GB is needed.

Before installing next to Windows:
1. Back up your files.
2. In Windows, turn off **BitLocker / Device encryption** for drive C:. Encrypted drives can't be shrunk, and
   **Install alongside** won't appear.
3. Turn off **Fast Startup** (Control Panel > Power Options > Choose what the power buttons do), then shut
   down Windows fully.
4. Turn off **Secure Boot** in the firmware settings.

The live session hides the internal drives from the file manager, so the Windows partition stays unmounted
and can be resized.

Windows keeps the hardware clock in local time and Linux in UTC, so Windows may show a wrong time after using
GorstakOS. Fix it once in Windows (admin terminal):
`reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f`

## Keyboard shortcuts

| Keys | Action |
|---|---|
| Windows key, Super+D | Start menu |
| Alt+F2 | Run a program |
| Super+E | Files |
| Super+Enter, Ctrl+Alt+T | Terminal |
| Super+L | Lock screen |
| Ctrl+Alt+Del | Shut down / reboot / lock / log out |
| Print | Screenshot of the whole screen |
| Shift+Print, Super+Shift+S | Screenshot of an area |
| Alt+F4 | Close window |
| Super+Up / Down / Left / Right | Maximize / minimize / snap left / snap right |

Screenshots go to Pictures/Screenshots and are copied to the clipboard. Right-click the desktop for a quick menu.

## Building

On Windows, run `build.ps1` with Docker Desktop (WSL 2 backend). On Linux:

```sh
docker run --rm --privileged -v "$PWD:/work" archlinux:latest bash /work/build.sh
```

The ISO is written to a timestamped directory under `out/`.

## Releases

Every push to `main` runs [Build & Test](.github/workflows/build-test.yml): configuration tests, the ISO
build, then a QEMU boot of that ISO that checks the desktop, Firefox, Pamac and the installer. Each stage runs
only if the previous one passed.

When Build & Test succeeds, [Release](.github/workflows/release.yml) publishes the exact ISO that booted, with
its checksum and the version's section of the [changelog](docs/changelog.md) as release notes. A version
is released once: to publish again, bump `VERSION` and add a changelog section. See
[project notes](docs/PROJECT.md) for the design.

## Known risks

- Rolling, auto-installed updates will occasionally break things. Snapshots are the safety net; restoring from
  a bcachefs snapshot is manual for now (copy files back from `/.snapshots`). Run `gorstak-doctor` for
  diagnostics.
- bcachefs is out of tree since Linux 6.18; its driver is rebuilt (DKMS) on every kernel update. The LTS kernel
  stays in the boot menu as a fallback.
- Automatic firmware flashing can brick a board if power is lost mid-flash.
- CachyOS and Chaotic-AUR are community build services you trust in addition to Arch. AUR packages are
  community-submitted build scripts; check what you install from there.

## Legal disclaimer

Installing this operating system can erase disks. Updates and firmware changes can leave hardware unable to boot. Verify the target disk and keep independent backups and recovery media before proceeding.

This project is provided as is. To the extent permitted by law, the authors and contributors disclaim warranties and liability for harm arising from its use. This notice does not change any applicable license or limit rights that the law protects.
