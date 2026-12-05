# Troubleshooting

## VM fails to start: cannot assign VFIO device

1. Shut down the VM.
2. Confirm both functions are bound to `vfio-pci`.
3. Confirm the XML passes both functions.
4. Confirm no host process has opened the NVIDIA GPU.
5. Check `sudo dmesg | grep -iE 'vfio|iommu'`.
6. Check `virsh -c qemu:///system start Windows-Gaming` output and
   `journalctl -u libvirtd --since '10 minutes ago'`.

Do not apply an ACS override merely to make a mixed IOMMU group look separate.
Passing other host devices can crash or destabilize the host.

## NVIDIA Code 43

Code 43 is not caused by Looking Glass itself. Confirm:

- the VM uses `host-passthrough` CPU mode;
- the `kvm.hidden` feature is enabled;
- the `hypervisor` CPU feature is disabled;
- both GPU functions are passed;
- Windows enumerates `ACPI\PNP0C0A` as an ACPI control-method battery;
- the GPU model matches the assigned ROM if a ROM is supplied;
- OVMF, guest NVIDIA driver, and chipset devices are compatible.

Remove an unnecessary VBIOS override before adding more VM concealment flags.
The reference VM's ROM is local and intentionally is not included.

For the reference RTX 5060 mobile GPU, the remaining Code 43 cause was the
missing guest battery. Compile `guest/acpi/ssdt-battery.dsl`, attach the AML with
`-acpitable`, then fully shut down and start the VM. Confirm the workaround in
Windows:

```powershell
Get-PnpDevice -PresentOnly |
  Where-Object { $_.Class -eq 'Battery' -or $_.FriendlyName -match 'RTX 5060' }

nvidia-smi
```

The battery and NVIDIA display device should both be `OK`; `nvidia-smi` should
communicate with the driver. A normal guest restart is not enough because ACPI
tables are fixed when QEMU starts.

## Mobile GPU power and Dynamic Boost

Code 43 being fixed does not mean the Windows guest has the full physical laptop
power-management platform. On the reference machine, the host reports the HP
firmware profile and Windows reports the NVIDIA power values below:

```sh
cat /sys/firmware/acpi/platform_profile
cat /sys/firmware/acpi/platform_profile_choices
cat /sys/class/power_supply/ACAD/online
```

```powershell
nvidia-smi -q -d POWER,PERFORMANCE,TEMPERATURE
nvidia-smi --query-gpu=timestamp,utilization.gpu,power.draw,temperature.gpu,clocks.current.graphics --format=csv -l 1
```

With AC connected and the host profile set to `performance`, the measured guest
limit is 80 W current/requested/default, while NVIDIA exposes 115 W as the
maximum and 5 W as the minimum. That higher maximum is not a guarantee that the
VM can use it: mobile Dynamic Boost requires the laptop's HP/NVIDIA platform
controller path. This VM does not currently export a working `NVDA0820` NVPCF
ACPI device, so sustained draw above the 80 W static ceiling should not be
assumed.

Set the host profile before starting the VM, then test under the same sustained
GPU workload when comparing profiles. A high reported maximum is not evidence
of actual power delivery. Do not flash a modified VBIOS or write arbitrary EC
registers to raise the limit. `nvidia-smi -pl` is also not a dependable laptop
TGP override; support varies by mobile GPU and driver.

## Black screen but the VM is running

- Check SPICE output during boot and recovery.
- Confirm the NVIDIA guest device is enabled and has a valid driver.
- Install the same Looking Glass release on both host and guest.
- Confirm that the IDD helper is running and no legacy host service is active.
- Check Looking Glass guest logs in the Windows ProgramData directory.
- Ensure the Looking Glass display is the active Windows display.

## Client reports permission denied

Check the IVSHMEM file and current group membership:

```bash
stat /dev/shm/looking-glass
id
```

Log out and back in after joining `kvm` or `libvirt`. Use the tmpfiles example
only if libvirt consistently creates the file without user access.

## Requested display mode is missing

The B8 IDD rejects modes that do not fit in the IVSHMEM allocation. Stop the VM,
increase the power-of-two shared-memory size, remove a stale file if needed,
and restart. At 1920x1200, 32 MiB is sufficient according to the B8 release
documentation; the reference VM uses 128 MiB.

## Audio is missing

The Looking Glass client uses PipeWire or PulseAudio on the Linux host. This VM
also uses SPICE audio with an ICH9 controller. Confirm:

```bash
pactl info
pw-cli info all
```

Looking Glass frame transport does not replace normal guest audio routing.

## Laptop stays warm after shutdown

First verify that the GPU process was shut down and the VM was powered off.
Normal hybrid-graphics systems may not need the same ACPI workaround. Only exact
matching Omen hardware should consider the experimental `s5-vfio` entry
described in [omen-acpi.md](omen-acpi.md), and it must be tested through that
toolkit's stock recovery workflow.
