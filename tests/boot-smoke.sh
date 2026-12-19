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
if [[ -r /dev/kvm && -w /dev/kvm ]]; then accel=kvm; fi
qemu-system-x86_64 -machine "q35,accel=$accel" -m 4096 -smp 2 \
  -display none -monitor none -serial "file:$tmp/serial.log" -no-reboot \
  -cdrom "$iso" -kernel "$tmp/kernel" -initrd "$tmp/initramfs" \
  -append 'archisobasedir=arch archisolabel=GORSTAKOS console=ttyS0,115200 systemd.unit=graphical.target gorstak.smoke=1' &
pid=$!
for ((i=0; i<480; i++)); do
  if [[ -f $tmp/serial.log ]] && grep -q GORSTAK_SMOKE_OK "$tmp/serial.log"; then
    echo "Live boot checks passed"; exit 0
  fi
  if [[ -f $tmp/serial.log ]] && grep -q GORSTAK_SMOKE_FAIL "$tmp/serial.log"; then break; fi
  kill -0 "$pid" 2>/dev/null || break
  sleep 1
done
echo "Live boot checks failed"
tail -n 150 "$tmp/serial.log" || true
exit 1
