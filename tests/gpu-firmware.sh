#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
source "$root/overlay/airootfs/usr/local/lib/gorstak/gpu-firmware.sh"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
device() {
  local id=$1 vendor=$2 class=$3 driver=${4:-}
  mkdir -p "$tmp/$id"
  printf '%s\n' "$vendor" > "$tmp/$id/vendor"
  printf '%s\n' "$class" > "$tmp/$id/class"
  if [[ -n $driver ]]; then ln -s "/drivers/$driver" "$tmp/$id/driver"; fi
}
[[ -z $(gorstak_gpu_firmware "$tmp") ]]
device network 0x10de 0x020000
device intel 0x8086 0x030000
[[ -z $(gorstak_gpu_firmware "$tmp") ]]
device amd 0x1002 0x030000 amdgpu
device nvidia 0x10de 0x030200
[[ $(gorstak_gpu_firmware "$tmp") == $'linux-firmware-amdgpu\nlinux-firmware-nvidia' ]]
rm "$tmp/amd/driver"
ln -s /drivers/radeon "$tmp/amd/driver"
[[ $(gorstak_gpu_firmware "$tmp") == $'linux-firmware-nvidia\nlinux-firmware-radeon' ]]
rm "$tmp/amd/driver"
[[ $(gorstak_gpu_firmware "$tmp") == $'linux-firmware-amdgpu\nlinux-firmware-nvidia\nlinux-firmware-radeon' ]]
