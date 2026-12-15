# GorstakOS

A bleeding-edge Arch Linux based distro in the spirit of Intel's Clear Linux, tuned for all hardware
(Intel, AMD and NVIDIA), not only Intel. Security fixes, kernels and drivers install automatically as soon as
they are released, and the system reboots on its own to apply them.

It ships only Firefox, a software manager and the tools to configure the system. Everything else is your choice:
install whatever you want from **Add/Remove Software**.

> **Status: 0.0.1, early preview.** The live desktop boots in a VM and on real hardware. The installer has been
> run next to Windows on one real PC; the other installer modes are untested. Back up your data before installing.

## What's in it

**Speed**
- `linux-cachyos` kernel (newest stable) with the `scx_cosmos` sched_ext CPU scheduler. `linux-cachyos-lts` is
  installed as a fallback entry in the boot menu.
- On first boot of the installed system, GorstakOS detects the CPU and switches to CachyOS's optimized package
  builds for it (x86-64-v3, x86-64-v4 or AMD Zen 4/5), then reinstalls every package from them.
- CachyOS system tuning, ananicy-cpp, gamemode, power-profiles-daemon, irqbalance, thermald (Intel only).
- labwc (Wayland) desktop, Openbox (X11) fallback session. Compressed RAM swap (zram).

**Always up to date**
- Arch Linux (rolling) with the [CachyOS](https://cachyos.org/) and [Chaotic-AUR](https://aur.chaotic.cx/) repos.
- Updates install every 10 minutes.
- When an update needs a reboot (kernel, drivers, firmware, systemd, glibc, OpenSSL), the system reboots at 04:00
  with a 5-minute warning.
- Firmware updates (UEFI/BIOS, SSD, Thunderbolt, peripherals) install automatically via fwupd, except on battery.

**Filesystem**
- **bcachefs** root by default (checksums, compression, copy-on-write). A read-only snapshot of the system is taken
  before every update (the last 10 are kept in `/.snapshots`).
- Btrfs, ext4 and XFS can be picked in the installer. On Btrfs, snapper takes the snapshots and GRUB can boot into them.

**Hardware**
- Intel and AMD GPUs: latest stable Mesa (OpenGL, Vulkan, VA-API).
- NVIDIA: nouveau/NVK on the live ISO. The installed system auto-installs `nvidia-open` (RTX 20/GTX 16 and newer),
  `nvidia-580xx` (GTX 900/10) or `nvidia-470xx` (Kepler) via CachyOS's `chwd`.
- Firefox with hardware video decoding on.

**Desktop**
- Taskbar with a start menu, open windows, tray (network, Bluetooth), volume, battery and clock.
- **Add/Remove Software** (pamac): Arch, CachyOS and Chaotic-AUR packages, the AUR and Flatpak (Flathub is added
  on first boot with internet).
- Settings in the start menu: Displays (multiple monitors, saved automatically), Sound, Network, Bluetooth.
- Screenshots, screen lock, notifications, volume/brightness/media keys.
- USB drives and phones show up in Files. Windows (NTFS) and exFAT drives work.

**Security**
- Firewall (ufw) blocks incoming connections by default. No SSH server running.
- AppArmor, Landlock, Yama and lockdown security modules; kernel and network sysctl hardening.
- Root login is locked on the installed system; your user gets admin rights through `sudo`.
- `arch-audit` for known CVEs. `sbctl` is included for Secure Boot with your own keys (setup step planned).

## Boot support
| Mode | Supported |
|---|---|
| Legacy BIOS / MBR | Yes |
| UEFI 64-bit and 32-bit | Yes |
| Secure Boot | No (turn it off to boot the ISO) |

## Download and try
Get the ISO (about 2.7 GB) from [Releases](https://github.com/Gorstaks/GorstaksOS/releases). GitHub limits release
files to 2 GiB, so the ISO comes in parts (`.iso.001`, `.iso.002`). Download all parts and the `.sha256` file into
one folder, then join them:

- Windows (Command Prompt): `copy /b gorstakos-2026.12.15-x86_64.iso.001 + gorstakos-2026.12.15-x86_64.iso.002 gorstakos-2026.12.15-x86_64.iso`
- Linux / macOS: `cat gorstakos-2026.12.15-x86_64.iso.0* > gorstakos-2026.12.15-x86_64.iso`

Check that the result matches the `.sha256` file: `Get-FileHash gorstakos-2026.12.15-x86_64.iso` (PowerShell) or
`sha256sum -c gorstakos-2026.12.15-x86_64.iso.sha256` (Linux). 7-Zip can also open `.iso.001` and join the parts.

Write the ISO to a USB stick (Rufus in ISO or DD mode, `dd`, or copy it to a Ventoy stick) or boot it in a VM
(VirtualBox, or Hyper-V Gen 2 with Secure Boot off). The live session logs in automatically as user `live`.

The live ISO also contains Arch's rescue tools (disk recovery, network tools). The installer removes them from
the installed system.

## Installing
Click **Install GorstakOS** on the taskbar (or in the start menu). The installer offers:
- **Erase disk**: GorstakOS only.
- **Install alongside**: next to Windows. Drag the slider to choose how much space GorstakOS gets.
  A boot menu then lets you pick GorstakOS or Windows at every start.
- **Manual partitioning**, and optional disk encryption.

Disk layout: EFI partition (UEFI only, the Windows one is reused when installing alongside), a 2 GiB ext4 `/boot`
(the boot loader can't read bcachefs), and the root filesystem in the rest. At least 20 GB is needed.

Before installing next to Windows:
1. Back up your files.
2. In Windows, turn off **BitLocker / Device encryption** for drive C: (encrypted drives can't be shrunk).
3. Turn off **Fast Startup** (Control Panel > Power Options > Choose what the power buttons do), then shut down Windows fully.
4. Turn off **Secure Boot** in the firmware settings.

Windows keeps the hardware clock in local time and Linux in UTC, so Windows may show a wrong time after using
GorstakOS. Fix it once in Windows (admin terminal):
`reg add "HKLM\SYSTEM\CurrentControlSet\Control\TimeZoneInformation" /v RealTimeIsUniversal /t REG_DWORD /d 1 /f`

On first boot with internet, GorstakOS installs the CPU-optimized packages and the right GPU driver in the
background. It reinstalls every package and rebuilds the bcachefs driver, which can take a while.
**Don't reboot or power off until it's finished:** an interrupted run can leave the main kernel unable to mount the
system. Check from a terminal with `systemctl status gorstak-hwsetup` (finished when it shows `inactive (dead)`).
If the PC doesn't boot after an interrupted run, pick **Advanced options > linux-cachyos-lts** in the boot menu.

At the login screen, labwc starts by default. Press **F3** to pick another session (Openbox); the choice is remembered.

## Keyboard shortcuts
| Keys | Action |
|---|---|
| Windows key, Super+D | Start menu |
| Super+E | Files |
| Super+Enter, Ctrl+Alt+T | Terminal |
| Super+L | Lock screen |
| Ctrl+Alt+Del | Shut down / reboot / lock / log out |
| Print | Screenshot of the whole screen |
| Shift+Print, Super+Shift+S | Screenshot of an area |
| Alt+F4 | Close window |
| Super+Up / Down / Left / Right | Maximize / minimize / snap left / snap right |
| Alt+Tab | Switch windows |

Screenshots go to Pictures/Screenshots and are copied to the clipboard. Right-click the desktop for a quick menu.

## Building
Requires Windows with Docker Desktop (WSL 2 backend).

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

The ISO is written to `out\`. See [docs/PROJECT.md](docs/PROJECT.md) for design decisions, layout and roadmap.

## Known risks
- Rolling, auto-installed updates will occasionally break things. Snapshots are the safety net, but restoring
  from a bcachefs snapshot is manual for now (copy files back from `/.snapshots`).
- bcachefs is out-of-tree since Linux 6.18; its driver is rebuilt (DKMS) on every kernel update. GorstakOS won't
  auto-reboot if that build fails, and the LTS kernel stays in the boot menu as a fallback.
- Automatic firmware flashing can brick a board if power is lost mid-flash.
- CachyOS and Chaotic-AUR are community build services you trust in addition to Arch. AUR packages are
  community-submitted build scripts; check what you install from there.
