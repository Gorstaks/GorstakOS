# GorstakOS

An Arch Linux based distro that behaves like Windows Insider Canary: the newest kernel, drivers and
security fixes install automatically, and the system reboots on its own to apply them.

> **Status: 0.0.1, early preview.** The ISO boots into a live desktop. There is no installer yet,
> and it has not been tested on real hardware. Don't rely on it for anything important.

## What's in it

**Base and updates**
- Arch Linux (rolling) with the [CachyOS](https://cachyos.org/) and [Chaotic-AUR](https://aur.chaotic.cx/) repos.
- Updates install every 10 minutes. Btrfs snapshots before and after each update allow rollback.
- When an update needs a reboot (kernel, drivers, firmware, systemd, glibc, OpenSSL), the system reboots at 04:00 with a 5-minute warning.
- Firmware updates (UEFI/BIOS, SSD, Thunderbolt, peripherals) install automatically via fwupd, except on battery.

**Performance**
- `linux-cachyos` kernel with the `scx_cosmos` sched_ext CPU scheduler.
- On the installed system, packages are rebuilt for your CPU: x86-64-v3, x86-64-v4 or AMD Zen 4/5.
- CachyOS system tuning, ananicy-cpp, gamemode, power-profiles-daemon, irqbalance, thermald (Intel).
- labwc (Wayland) desktop, Openbox (X11) fallback. Compressed RAM swap (zram).

**Hardware**
- Intel and AMD GPUs: latest stable Mesa (OpenGL, Vulkan, VA-API).
- NVIDIA: nouveau/NVK on the live ISO. The installed system auto-installs `nvidia-open` (RTX 20/GTX 16 and newer),
  `nvidia-580xx` (GTX 900/10) or `nvidia-470xx` (Kepler) via CachyOS's `chwd`.
- Firefox with hardware video decoding on.

**Security**
- Firewall (ufw) blocks incoming connections by default. No SSH server running.
- AppArmor, Landlock, Yama and lockdown security modules; kernel and network sysctl hardening.
- `arch-audit` for known CVEs; `sbctl` for Secure Boot with your own keys (installer step, planned).

## Boot support
| Mode | Supported |
|---|---|
| Legacy BIOS / MBR | Yes |
| UEFI 64-bit and 32-bit | Yes |
| Secure Boot | No (turn it off to boot the ISO) |

## Download and try
Get the ISO from [Releases](https://github.com/Gorstaks/GorstaksOS/releases). Write it to a USB stick
(e.g. with Rufus in DD mode, or `dd`) or boot it in a VM (VirtualBox, or Hyper-V Gen 2 with Secure Boot off).
The live session logs in automatically as user `live`.

## Building
Requires Windows with Docker Desktop (WSL 2 backend).

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```

The ISO is written to `out\`. See [docs/PROJECT.md](docs/PROJECT.md) for design decisions, layout and roadmap.

## Known risks
- Rolling, auto-installed updates will occasionally break things. Rollback via snapshots is the safety net.
- Automatic firmware flashing can brick a board if power is lost mid-flash.
- CachyOS and Chaotic-AUR are community build services you trust in addition to Arch.
