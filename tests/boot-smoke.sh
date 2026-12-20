#!/usr/bin/env bash
set -euo pipefail
mapfile -t images < <(find out -type f -name '*.iso' -print)
(( ${#images[@]} == 1 )) || { echo "Expected one ISO"; exit 1; }
tmp=$(mktemp -d)
pid=
cleanup() {
  if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; fi
  rm -rf "$tmp"
}
trap cleanup EXIT
iso=$(realpath "${images[0]}")
xorriso -osirrox on -indev "$iso" \
  -extract /arch/boot/x86_64/vmlinuz-linux-cachyos "$tmp/kernel" \
  -extract /arch/boot/x86_64/initramfs-linux-cachyos.img "$tmp/initramfs"
accel=tcg
if [[ -r /dev/kvm && -w /dev/kvm ]]; then
  # Opening the device is insufficient if nested virtualization is unavailable.
  if timeout 3 qemu-system-x86_64 -machine q35,accel=kvm -nodefaults -display none \
      -monitor none -serial none -S >/dev/null 2>&1; then
    accel=kvm
  else
    status=$?
    if [[ $status == 124 ]]; then accel=kvm; fi
  fi
fi
echo "Testing live boot with $accel acceleration"
qemu-system-x86_64 -machine "q35,accel=$accel" -m 4096 -smp 2 \
  -display none -monitor none -qmp "unix:$tmp/qmp,server=on,wait=off" \
  -serial "file:$tmp/serial.log" -no-reboot \
  -cdrom "$iso" -kernel "$tmp/kernel" -initrd "$tmp/initramfs" \
  -append 'archisobasedir=arch archisolabel=GORSTAKOS console=ttyS0,115200 systemd.unit=graphical.target systemd.mask=serial-getty@ttyS0.service systemd.show_status=false gorstak.smoke=1' &
pid=$!
for ((i=0; i<1200; i++)); do
  if [[ -f $tmp/serial.log ]] && grep -q GORSTAK_SMOKE_OK "$tmp/serial.log"; then
    python3 tests/check-display.py "$tmp/qmp" "$tmp/frame.ppm" "${RUNNER_TEMP:-$tmp}/live-desktop.png"
    echo "Live boot and wallpaper checks passed"; exit 0
  fi
  if [[ -f $tmp/serial.log ]] && grep -q GORSTAK_SMOKE_FAIL "$tmp/serial.log"; then break; fi
  kill -0 "$pid" 2>/dev/null || break
  if (( i > 0 && i % 60 == 0 )); then echo "Live boot still running after $i seconds"; fi
  sleep 1
done
echo "Live boot checks failed"
grep GORSTAK_SMOKE_ "$tmp/serial.log" || true
tail -n 150 "$tmp/serial.log" || true
exit 1
