#!/usr/bin/env bash
set -euo pipefail

gpu_bdf=${GPU_BDF:-0000:01:00.0}
audio_bdf=${AUDIO_BDF:-0000:01:00.1}
failures=0

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    failures=$((failures + 1))
}

for command in lscpu lspci; do
    if ! command -v "$command" >/dev/null 2>&1; then
        fail "required command not found: $command"
    fi
done

if ((failures)); then
    exit 1
fi

printf 'CPU virtualization: '
virtualization=$(lscpu | awk -F: '/^Virtualization:/ {gsub(/^[[:space:]]+/, "", $2); print $2}')
printf '%s\n\n' "${virtualization:-not reported}"

cmdline=$(sed -E 's/(^| )(root|cryptdevice)=[^ ]+/\1\2=REDACTED/g' /proc/cmdline)
printf 'Kernel command line:\n  %s\n\n' "$cmdline"

printf 'Target PCI functions:\n'
for bdf in "$gpu_bdf" "$audio_bdf"; do
    if [[ ! -d /sys/bus/pci/devices/$bdf ]]; then
        fail "PCI device $bdf does not exist"
        continue
    fi
    printf '  %s  %s\n' "$bdf" "$(lspci -s "${bdf#0000:}" -nn)"
done

if ((failures)); then
    exit 1
fi

gpu_group_path=$(readlink -f "/sys/bus/pci/devices/$gpu_bdf/iommu_group")
audio_group_path=$(readlink -f "/sys/bus/pci/devices/$audio_bdf/iommu_group")

if [[ -z $gpu_group_path || -z $audio_group_path ]]; then
    fail "IOMMU groups are unavailable; enable IOMMU in UEFI and the kernel"
    exit 1
fi

gpu_group=$(basename "$gpu_group_path")
audio_group=$(basename "$audio_group_path")

printf '\nIOMMU group %s (%s):\n' "$gpu_group" \
    "/sys/kernel/iommu_groups/$gpu_group"

mapfile -t group_devices < <(
    find "/sys/kernel/iommu_groups/$gpu_group/devices" \
        -mindepth 1 -maxdepth 1 -type l -printf '%f\n' | sort
)

for bdf in "${group_devices[@]}"; do
    printf '  %s  %s\n' "$bdf" "$(lspci -s "${bdf#0000:}" -nn)"
done

if [[ $gpu_group != "$audio_group" ]]; then
    fail "GPU and audio function are in different IOMMU groups"
fi

if [[ ${#group_devices[@]} -ne 2 ]] ||
   [[ ! " ${group_devices[*]} " =~ " $gpu_bdf " ]] ||
   [[ ! " ${group_devices[*]} " =~ " $audio_bdf " ]]; then
    fail "IOMMU group is not exactly the selected GPU and audio functions"
fi

printf '\nCurrent drivers:\n'
for bdf in "$gpu_bdf" "$audio_bdf"; do
    driver_path="/sys/bus/pci/devices/$bdf/driver"
    driver=none
    if [[ -L $driver_path ]]; then
        driver=$(basename "$(readlink -f "$driver_path")")
    fi
    printf '  %s: %s\n' "$bdf" "$driver"
    if [[ $driver != vfio-pci ]]; then
        fail "$bdf is not bound to vfio-pci"
    fi
done

printf '\nLoaded VFIO modules:\n'
if command -v lsmod >/dev/null 2>&1; then
    lsmod | awk '/^vfio(_|[[:space:]])/ {printf "  %s\n", $1}' || true
fi

printf '\nLooking Glass shared memory:\n'
if [[ -e /dev/shm/looking-glass ]]; then
    stat -c '  %n: %s bytes, %A, %U:%G' /dev/shm/looking-glass
else
    printf '  not present (expected while the VM is stopped)\n'
fi

printf '\nResult: '
if ((failures)); then
    printf 'NOT READY\n'
    exit 1
fi

printf 'READY\n'
