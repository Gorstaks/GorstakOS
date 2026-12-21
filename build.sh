#!/usr/bin/env bash
# Runs INSIDE an Arch Linux container (see build.ps1). Builds the GorstakOS ISO.
# Starts from Arch's official "releng" archiso profile and applies ./overlay on top.
set -euo pipefail
SRC=/work
PROFILE=/tmp/profile
WORKDIR=${GORSTAK_WORKDIR:-/tmp/archiso-work}
[[ $WORKDIR == /tmp/archiso-work || $WORKDIR == /build-work/archiso-work ]] ||
  { echo "Unexpected work directory" >&2; exit 1; }
VERSION=$(cat "$SRC/VERSION")
[[ $VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid VERSION" >&2; exit 1; }
OUT="$SRC/out/$VERSION-$(date -u +%Y%m%dT%H%M%SZ)"

CACHYOS_KEY=F3B607488DB35A47
CHAOTIC_KEY=3056513887B78AEB
CHAOTIC_CDN=https://cdn-mirror.chaotic.cx/chaotic-aur

# Adds the extra repos to a pacman.conf:
#   [cachyos] above [core] (CachyOS builds win), [multilib] enabled, [chaotic-aur] last.
add_repos() {
  local conf=$1
  grep -q '^\[cachyos\]' "$conf" || \
    sed -i '0,/^\[core\]/s||[cachyos]\nInclude = /etc/pacman.d/cachyos-mirrorlist\n\n[core]|' "$conf"
  sed -i '/^#\[multilib\]$/{s/^#//;n;s/^#//}' "$conf"
  grep -q '^\[chaotic-aur\]' "$conf" || \
    printf '\n[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist\n' >> "$conf"
}

echo "==> Setting up CachyOS + Chaotic-AUR repos in the build container"
pacman-key --init
pacman-key --populate archlinux
for k in "$CACHYOS_KEY" "$CHAOTIC_KEY"; do
  pacman-key --recv-keys "$k" --keyserver keyserver.ubuntu.com
  pacman-key --lsign-key "$k"
done
# Bootstrap mirrorlist; replaced by the real one from cachyos-mirrorlist below.
[ -f /etc/pacman.d/cachyos-mirrorlist ] || \
  echo 'Server = https://mirror.cachyos.org/repo/$arch/$repo' > /etc/pacman.d/cachyos-mirrorlist
pacman -U --noconfirm --needed "$CHAOTIC_CDN/chaotic-keyring.pkg.tar.zst" "$CHAOTIC_CDN/chaotic-mirrorlist.pkg.tar.zst"
add_repos /etc/pacman.conf

echo "==> Installing archiso"
pacman -Syu --noconfirm --needed --overwrite /etc/pacman.d/cachyos-mirrorlist \
  archiso cachyos-keyring cachyos-mirrorlist imagemagick ttf-dejavu binutils
# Trust every packager key shipped in the archlinux, cachyos and chaotic keyrings.
pacman-key --populate

# Fail early if the rolling repositories no longer provide a target package.
mapfile -t target_packages < <(sed -n 's/^  - //p' "$SRC/overlay/airootfs/usr/share/gorstak-installer/modules/pacstrap.conf")
[[ ${#target_packages[@]} -gt 0 ]] || { echo "Target package list is empty"; exit 1; }
pacman -Sp --noconfirm --print-format '%n' "${target_packages[@]}" >/dev/null
pacman -Sp --noconfirm --print-format '%n' \
  linux-firmware-amdgpu linux-firmware-radeon linux-firmware-nvidia >/dev/null
# --- bcachefs driver for the live kernel ---------------------------------------
# bcachefs is out of tree, so it is built here with DKMS and only the finished
# module goes into the ISO. Headers, compiler and DKMS stay in the build container.
echo "==> Building the bcachefs module for the live kernel"
pacman -S --noconfirm --needed dkms linux-cachyos-headers bcachefs-dkms clang llvm lld
LIVE_KVER=$(pacman -Ql linux-cachyos-headers | awk '$2 ~ "^/usr/lib/modules/[^/]+/$" {print $2; exit}')
LIVE_KVER=${LIVE_KVER%/}; LIVE_KVER=${LIVE_KVER##*/}
[[ -n $LIVE_KVER && -d /usr/lib/modules/$LIVE_KVER/build ]] || { echo "Kernel headers not found"; exit 1; }
BCH_SRC=$(find /usr/src -maxdepth 1 -type d -name 'bcachefs-*' | sort -V | tail -n 1)
BCH_VER=${BCH_SRC##*/bcachefs-}
[[ -n $BCH_SRC && -n $BCH_VER ]] || { echo "bcachefs DKMS source not found"; exit 1; }
# The bcachefs-dkms pacman hook usually builds the module already; installing it
# again makes DKMS abort with "already installed" (exit 6).
if ! compgen -G "/usr/lib/modules/$LIVE_KVER/updates/dkms/bcachefs.ko*" >/dev/null; then
  dkms install --no-depmod --force -m bcachefs -v "$BCH_VER" -k "$LIVE_KVER"
fi
BCH_KO=$(find "/usr/lib/modules/$LIVE_KVER" -name 'bcachefs.ko*' -print -quit)
[[ -n $BCH_KO ]] || { echo "bcachefs module was not built for $LIVE_KVER"; exit 1; }
echo "==> bcachefs $BCH_VER built for $LIVE_KVER"

echo "==> Preparing profile from releng"
rm -rf "$PROFILE" "$WORKDIR"
cp -r /usr/share/archiso/configs/releng "$PROFILE"
add_repos "$PROFILE/pacman.conf"

# --- Packages -------------------------------------------------------------
# Do not inherit the rescue ISO's large tool collection. Start from the
# explicit boot base and add only the desktop and installer dependencies.
cp "$SRC/overlay/packages.base" "$PROFILE/packages.x86_64"
case ${GORSTAK_EDITION:-slim} in
  slim) ;;
  full) printf '\nlinux-cachyos-lts\nlinux-cachyos-lts-headers\n' >> "$PROFILE/packages.x86_64" ;;
  *) echo "GORSTAK_EDITION must be slim or full" >&2; exit 1 ;;
esac
sed -e 's/\r$//' -e 's/#.*//' -e 's/[[:space:]]*$//' -e 's/^[[:space:]]*//' "$SRC/overlay/packages.extra" \
  | grep -v '^$' >> "$PROFILE/packages.x86_64"
sort -u -o "$PROFILE/packages.x86_64" "$PROFILE/packages.x86_64"

# --- Kernel: point boot loaders at linux-cachyos --------------------------------
grep -rl 'vmlinuz-linux\|initramfs-linux' "$PROFILE/syslinux" "$PROFILE/grub" "$PROFILE/efiboot" \
  | xargs -r sed -i -e 's|vmlinuz-linux\b|vmlinuz-linux-cachyos|g' \
                    -e 's|initramfs-linux\.img|initramfs-linux-cachyos.img|g'

# --- Find the boot medium by label, not UUID ----------------------------------
# Ventoy maps the ISO to a device-mapper disk and only links it by label, so the
# default UUID search (archisosearchuuid) never finds it. Label search works on
# Ventoy, plain USB sticks (dd/Rufus), CD/DVD and VMs.
grep -rl 'archisosearchuuid=%ARCHISO_UUID%' "$PROFILE/syslinux" "$PROFILE/grub" "$PROFILE/efiboot" \
  | xargs -r sed -i 's|archisosearchuuid=%ARCHISO_UUID%|archisolabel=%ARCHISO_LABEL%|g'
if grep -rq 'archisosearchuuid' "$PROFILE/syslinux" "$PROFILE/efiboot"; then
  echo "==> ERROR: boot entries still use archisosearchuuid"; exit 1
fi
grep -rq 'archisolabel=%ARCHISO_LABEL%' "$PROFILE/syslinux" "$PROFILE/efiboot" \
  || { echo "==> ERROR: archisolabel not set in boot entries"; exit 1; }

# --- Kernel parameters: turn on AppArmor (built into linux-cachyos, off by default) ---
LSM='lsm=landlock,lockdown,yama,integrity,apparmor,bpf'
grep -rl 'archisobasedir=%INSTALL_DIR%' "$PROFILE/syslinux" "$PROFILE/grub" "$PROFILE/efiboot" \
  | xargs -r sed -i "s|archisobasedir=%INSTALL_DIR%|archisobasedir=%INSTALL_DIR% cow_spacesize=50% $LSM|g"

# --- Branding / profiledef ------------------------------------------------
sed -i \
  -e 's|^iso_name=.*|iso_name="gorstakos"|' \
  -e "s|^iso_version=.*|iso_version=\"$VERSION\"|" \
  -e 's|^iso_label=.*|iso_label="GORSTAKOS"|' \
  -e 's|^iso_publisher=.*|iso_publisher="Gorstaks <https://github.com/Gorstaks/GorstakOS>"|' \
  -e 's|^iso_application=.*|iso_application="GorstakOS Live/Install Medium"|' \
  "$PROFILE/profiledef.sh"
grep -rl "Arch Linux" "$PROFILE/syslinux" "$PROFILE/grub" "$PROFILE/efiboot" 2>/dev/null \
  | xargs -r sed -i 's/Arch Linux/GorstakOS/g'

# --- Overlay files --------------------------------------------------------
cp -a "$SRC/overlay/airootfs/." "$PROFILE/airootfs/"
# Prebuilt bcachefs module. The kernel package's depmod hook indexes it.
install -Dm644 "$BCH_KO" "$PROFILE/airootfs/usr/lib/modules/$LIVE_KVER/updates/dkms/${BCH_KO##*/}"
# Live + installed system use the same repos as the build.
cp "$PROFILE/pacman.conf" "$PROFILE/airootfs/etc/pacman.conf"
# --- Wallpaper and installer logo (generated, so no binary files in git) ---------
FONT_B=/usr/share/fonts/TTF/DejaVuSans-Bold.ttf
FONT=/usr/share/fonts/TTF/DejaVuSans.ttf
WP="$PROFILE/airootfs/usr/share/backgrounds/gorstakos"
BR="$PROFILE/airootfs/usr/share/gorstak-installer/branding/gorstakos"
mkdir -p "$WP" "$BR" "$PROFILE/airootfs/usr/share/pixmaps"
magick -size 1920x1080 gradient:'#0f2027-#2c5364' \
  -font "$FONT_B" -pointsize 120 -fill '#ffffffd8' -gravity center -annotate +0-40 'GorstakOS' \
  -font "$FONT" -pointsize 34 -fill '#ffffff90' -annotate +0+70 'Always up to date' \
  "$WP/default.png"
magick -size 256x256 xc:none -fill '#2c7be5' -draw 'circle 128,128 128,8' \
  -font "$FONT_B" -pointsize 150 -fill white -gravity center -annotate +0+4 'G' "$BR/logo.png"
magick -size 640x300 gradient:'#0f2027-#2c5364' \
  -font "$FONT_B" -pointsize 64 -fill white -gravity center -annotate +0-20 'GorstakOS' \
  -font "$FONT" -pointsize 22 -fill '#ffffffb0' -annotate +0+45 'Welcome to the installer' "$BR/welcome.png"
cp "$BR/logo.png" "$PROFILE/airootfs/usr/share/pixmaps/gorstakos.png"

# Stage the installed-system configuration for the network installer.
TARGET="$PROFILE/airootfs/usr/share/gorstak-installer/target-overlay"
mkdir -p "$TARGET/etc" "$TARGET/usr/local/bin" "$TARGET/usr/local/share/applications" \
  "$TARGET/usr/share/backgrounds" "$TARGET/usr/share/pixmaps"
for path in firefox scx_loader sysctl.d ufw zram-generator.conf hostname; do
  cp -a "$PROFILE/airootfs/etc/$path" "$TARGET/etc/"
done
mkdir -p "$TARGET/etc/pacman.d" "$TARGET/etc/systemd/system"
cp -a "$SRC/overlay/target-hooks" "$TARGET/etc/pacman.d/hooks"
cp -a "$PROFILE/airootfs/etc/systemd/system"/gorstak-* "$TARGET/etc/systemd/system/"
mkdir -p "$TARGET/etc/greetd"
cp "$PROFILE/airootfs/etc/greetd/config.installed.toml" "$TARGET/etc/greetd/config.toml"
cp -a "$SRC/overlay/skel/." "$TARGET/etc/skel/"
for file in "$PROFILE/airootfs/usr/local/bin"/gorstak-*; do
  case ${file##*/} in gorstak-installer|gorstak-deploy-overlay|gorstak-live-*) continue ;; esac
  cp -a "$file" "$TARGET/usr/local/bin/"
done
cp -a "$PROFILE/airootfs/usr/local/lib" "$TARGET/usr/local/"
for file in "$PROFILE/airootfs/usr/local/share/applications"/*.desktop; do
  case ${file##*/} in gorstak-installer*.desktop) continue ;; esac
  cp -a "$file" "$TARGET/usr/local/share/applications/"
done
cp -a "$WP" "$TARGET/usr/share/backgrounds/"
cp -a "$PROFILE/airootfs/usr/share/pixmaps/gorstakos.png" "$TARGET/usr/share/pixmaps/"
chown -R 0:0 "$TARGET"
find "$TARGET" -type f -exec chmod 0644 {} +
chmod 0755 "$TARGET/usr/local/bin/"* "$TARGET/etc/skel/.config/labwc/autostart"

# Windows line endings break shell scripts and configs: strip CR from every text file.
{ grep -rlI $'\r' "$PROFILE" || true; } | xargs -r sed -i 's/\r$//'

# --- Live user "live" (empty password, passwordless sudo) ------------------
echo 'live:x:1000:1000::/home/live:/bin/bash' >> "$PROFILE/airootfs/etc/passwd"
echo 'live:x:1000:'                           >> "$PROFILE/airootfs/etc/group"
echo 'live::14871:0:99999:7:::'               >> "$PROFILE/airootfs/etc/shadow"
mkdir -p "$PROFILE/airootfs/home/live"
cp -a /etc/skel/. "$PROFILE/airootfs/home/live/" 2>/dev/null || true
cp -a "$SRC/overlay/skel/." "$PROFILE/airootfs/home/live/"
# Same desktop setup for users created by the installer
mkdir -p "$PROFILE/airootfs/etc/skel"
cp -a "$SRC/overlay/skel/." "$PROFILE/airootfs/etc/skel/"
{ grep -rlI $'\r' "$PROFILE/airootfs/home/live" "$PROFILE/airootfs/etc/skel" || true; } | xargs -r sed -i 's/\r$//'

# --- Services (symlinks created here because Windows can't store them) ------
SYS="$PROFILE/airootfs/etc/systemd/system"
mkdir -p "$SYS/multi-user.target.wants" "$SYS/sockets.target.wants"
# Replace releng's systemd-networkd setup with NetworkManager
rm -f "$SYS"/multi-user.target.wants/systemd-networkd.service \
      "$SYS"/sockets.target.wants/systemd-networkd.socket \
      "$SYS"/multi-user.target.wants/iwd.service \
      "$SYS"/multi-user.target.wants/sshd.service \
      "$SYS"/network-online.target.wants/systemd-networkd-wait-online.service   # NetworkManager is used instead
ln -sf /usr/lib/systemd/system/NetworkManager.service "$SYS/multi-user.target.wants/NetworkManager.service"
# Performance tuning, firewall, AppArmor and firmware services are installed and
# enabled on the target only (services-systemd.conf). The live ISO doesn't carry them.
# Graphical login via greetd (live config auto-logs into the desktop)
ln -sf /usr/lib/systemd/system/greetd.service "$SYS/display-manager.service"
ln -sf /etc/systemd/system/gorstak-live-smoke.service "$SYS/multi-user.target.wants/gorstak-live-smoke.service"
ln -sf /etc/systemd/system/gorstak-live-baseline.service "$SYS/multi-user.target.wants/gorstak-live-baseline.service"
# NOTE: gorstak-update.timer, gorstak-reboot.timer, gorstak-firmware-update.timer and
#       gorstak-hwsetup.service are intentionally NOT enabled
#       on the live ISO. The installer enables them on the installed system.

# --- Permissions -------------------------------------------------------------
cat >> "$PROFILE/profiledef.sh" <<'EOF'
file_permissions+=(
  ["/usr/local/bin/gorstak-live-smoke"]="0:0:755"
  ["/usr/local/bin/gorstak-live-baseline"]="0:0:755"
  ["/usr/local/bin/gorstak-update"]="0:0:755"
  ["/usr/local/bin/gorstak-check-updates"]="0:0:755"
  ["/usr/local/bin/gorstak-update-notify"]="0:0:755"
  ["/usr/local/bin/gorstak-software"]="0:0:755"
  ["/usr/local/bin/gorstak-doctor"]="0:0:755"
  ["/usr/local/lib/gorstak/update-guard.sh"]="0:0:644"
  ["/usr/local/bin/gorstak-hwsetup"]="0:0:755"
  ["/usr/local/bin/gorstak-reboot"]="0:0:755"
  ["/usr/local/bin/gorstak-firmware-update"]="0:0:755"
  ["/usr/local/bin/gorstak-installer"]="0:0:755"
  ["/usr/local/bin/gorstak-deploy-overlay"]="0:0:755"
  ["/usr/local/bin/gorstak-install-target"]="0:0:755"
  ["/usr/local/bin/gorstak-install-finish"]="0:0:755"
  ["/usr/local/bin/gorstak-install-hardware"]="0:0:755"
  ["/usr/local/bin/gorstak-transfer-software"]="0:0:755"
  ["/usr/local/bin/gorstak-live-cpu-repos"]="0:0:755"
  ["/usr/local/bin/gorstak-start-menu"]="0:0:755"
  ["/usr/local/bin/gorstak-power-menu"]="0:0:755"
  ["/usr/local/bin/gorstak-lock"]="0:0:755"
  ["/usr/local/bin/gorstak-screenshot"]="0:0:755"
  ["/usr/local/bin/gorstak-displays"]="0:0:755"
  ["/usr/local/bin/gorstak-snapshot"]="0:0:755"
  ["/etc/sudoers.d/10-live"]="0:0:440"
  ["/home/live"]="1000:1000:750"
)
EOF

# --- Installer fix: pin kpmcore to the version cachyos-calamares was built against ---
# cachyos-calamares links libkpmcore.so.13, but Arch moved kpmcore to .so.14 (26.11+).
# A local repo listed first makes pacman take kpmcore 26.08.3 (last .so.13 release,
# Arch-signed) for the ISO. Added AFTER airootfs/etc/pacman.conf was copied, so the live
# and installed systems don't see this repo. The installer removes Calamares (and with it
# this kpmcore) from the installed system, so normal updates take over there.
KPM_VER=26.08.3-1
LOCALREPO=/tmp/gorstak-localrepo
rm -rf "$LOCALREPO"; mkdir -p "$LOCALREPO"
for f in "kpmcore-$KPM_VER-x86_64.pkg.tar.zst" "kpmcore-$KPM_VER-x86_64.pkg.tar.zst.sig"; do
  curl -fsSL -o "$LOCALREPO/$f" "https://archive.archlinux.org/packages/k/kpmcore/$f"
done
repo-add -q "$LOCALREPO/gorstak-local.db.tar.gz" "$LOCALREPO/kpmcore-$KPM_VER-x86_64.pkg.tar.zst"
sed -i "0,/^\[cachyos\]/s||[gorstak-local]\nSigLevel = Required DatabaseOptional\nServer = file://$LOCALREPO\n\n[cachyos]|" "$PROFILE/pacman.conf"
grep -q '^\[gorstak-local\]' "$PROFILE/pacman.conf" || { echo "==> ERROR: local repo not added"; exit 1; }

# --- Build ---------------------------------------------------------------------
if [[ ${GORSTAK_EDITION:-slim} == slim ]]; then
  # Apply only to image assembly, after copying the runtime pacman.conf.
  sed -i '/^\[options\]$/a NoExtract = usr/share/man/* usr/share/info/* usr/share/doc/* !usr/share/doc/*/COPYING* !usr/share/doc/*/LICENSE*' "$PROFILE/pacman.conf"
  cat >> "$PROFILE/profiledef.sh" <<'EOF'

airootfs_image_type="squashfs"
airootfs_image_tool_options=(-comp xz -b 1M -Xbcj x86 -noappend)
EOF
fi
mkdir -p "$SRC/out"
mkdir "$OUT"
echo "==> Building ISO"
mkarchiso -v -w "$WORKDIR" -o "$OUT" "$PROFILE"

# Optional DKMS drivers are downloaded by the installer, not built into the ISO.
missing=0
# The installer must be able to load all of its libraries.
AIR="$WORKDIR/x86_64/airootfs"
echo "==> Largest build components (bytes, before ISO packaging)"
if [[ -d $WORKDIR/iso ]]; then
  du -ab "$WORKDIR/iso" | sort -nr | sed -n '1,25p'
fi
echo "==> Largest live directories (uncompressed bytes)"
du -b --max-depth=2 "$AIR/usr" | sort -nr | sed -n '1,35p'
echo "==> Largest individual live files (bytes)"
find "$AIR/usr" -type f -printf '%s %p\n' | sort -nr | sed -n '1,30p'
installed=$(arch-chroot "$AIR" pacman -Qq)
for pkg in openbox xorg-server xorg-xinit linux-cachyos-headers bcachefs-dkms dkms gcc clang \
           linux-firmware-amdgpu linux-firmware-radeon linux-firmware-nvidia; do
  if grep -Fxq "$pkg" <<< "$installed"; then
    echo "==> ERROR: optional package $pkg was included in the live image"; missing=1
  fi
done
# The prebuilt bcachefs module must match the kernel that ended up in the ISO.
if [[ ! -f $AIR/usr/lib/modules/$LIVE_KVER/pkgbase ]]; then
  echo "==> ERROR: live kernel is not $LIVE_KVER (repository changed during the build)"; missing=1
elif ! arch-chroot "$AIR" modinfo -k "$LIVE_KVER" -F filename bcachefs >/dev/null; then
  echo "==> ERROR: bcachefs module is not usable by the live kernel"; missing=1
else
  echo "==> bcachefs module OK for $LIVE_KVER"
fi
for module in pacstrap partition; do
  [ -d "$AIR/usr/lib/calamares/modules/$module" ] ||
    { echo "==> ERROR: Calamares module $module is missing"; missing=1; }
done
[ -x "$AIR/etc/calamares/scripts/pacstrap_calamares" ] ||
  { echo "==> ERROR: Calamares pacstrap helper is missing"; missing=1; }
if [ ! -x "$AIR/usr/bin/pamac-manager" ]; then
  echo "==> ERROR: Add/Remove Software executable missing"; missing=1
elif ! libs=$(arch-chroot "$AIR" /usr/bin/ldd /usr/bin/pamac-manager 2>&1) || grep -q 'not found' <<< "$libs"; then
  echo "==> ERROR: Pamac libraries could not be resolved: $libs"; missing=1
else
  echo "==> Pamac library check OK"
fi
for lib in $(readelf -d "$AIR"/usr/lib/libcalamares*.so* "$AIR"/usr/lib/calamares/modules/*/*.so 2>/dev/null \
             | grep -o 'libkpmcore[^]]*' | sort -u); do
  if [ -e "$AIR/usr/lib/$lib" ]; then
    echo "==> Installer library OK: $lib"
  else
    echo "==> ERROR: installer needs $lib, which is not in the ISO"; missing=1
  fi
done
if [ "$missing" = 1 ]; then
  for f in "$OUT"/*.iso; do mv -f "$f" "$f.BROKEN"; done
  exit 1
fi
echo "==> Done. ISO in $OUT"
