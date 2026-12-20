#!/usr/bin/env bash
# Print GPU firmware packages for PCI display devices.
gorstak_gpu_firmware() {
  local device vendor class driver
  local -A selected=()
  for device in "${1:-/sys/bus/pci/devices}"/*; do
    [[ -r $device/class && -r $device/vendor ]] || continue
    read -r class < "$device/class"
    [[ $class == 0x03* ]] || continue
    read -r vendor < "$device/vendor"
    case $vendor in
      0x10de) selected[linux-firmware-nvidia]=1 ;;
      0x1002)
        driver=$(readlink "$device/driver" || true)
        case ${driver##*/} in
          amdgpu) selected[linux-firmware-amdgpu]=1 ;;
          radeon) selected[linux-firmware-radeon]=1 ;;
          *) selected[linux-firmware-amdgpu]=1; selected[linux-firmware-radeon]=1 ;;
        esac
        ;;
    esac
  done
  if (( ${#selected[@]} )); then printf '%s\n' "${!selected[@]}" | sort; fi
}
