# HP Omen VFIO and Looking Glass setup

This repository documents the single-GPU-display VFIO layout used on an HP Omen
16 laptop. Linux remains on the AMD integrated GPU while a Windows 11 virtual
machine receives the NVIDIA dGPU. The Windows display is presented on the Linux
desktop with [Looking Glass](https://looking-glass.io/).

The files here are examples, not a universal installer. PCI addresses, IDs,
IOMMU groups, firmware, storage paths, CPU topology, and GPU ROM requirements
vary between machines. Review every value before installing anything.

## Current working baseline

- HP Omen Gaming Laptop 16 (`16-ap0xxx`), board `8E35`, BIOS `F.13`
- AMD Ryzen 9 8940HX: 16 cores / 32 threads
- AMD Radeon 610M for the CachyOS host
- NVIDIA GeForce RTX 5060 Max-Q passed to Windows
- 32 GiB installed RAM; 16 GiB assigned to Windows
- 1920x1200, 144 Hz internal display
- CachyOS with Linux 7.3.7, QEMU 11.1, and libvirt 12.10 at capture time
- Looking Glass B8-rc1 on both sides of the connection
- 128 MiB IVSHMEM over standard `/dev/shm` transport
- Secure Boot, TPM 2.0, UEFI, SPICE, and a VirtIO-SCSI system disk
- Windows sees 8151 MiB of RTX 5060 VRAM with `nvidia-smi` working
- AC-powered `performance` profile: 80 W guest power ceiling, 115 W GPU maximum

The complete machine inventory is in [docs/hardware.md](docs/hardware.md).

## Topology

```text
Laptop
|-- AMD Radeon 610M ---------------- Linux host, compositor, Looking Glass client
|-- NVIDIA RTX 5060 + HDMI audio ---- vfio-pci -> Windows 11 VM
`-- 128 MiB /dev/shm/looking-glass -- shared frame buffer
```

The NVIDIA GPU and its audio function are alone in IOMMU group 15:

```text
0000:01:00.0  NVIDIA RTX 5060 Mobile
0000:01:00.1  NVIDIA HD Audio
```

No ACS override is used. Passing this entire isolated group is important;
confirm the grouping on your own host before copying the PCI examples.

## RTX 5060 mobile Code 43 fix

On the reference guest, Windows detected the passed GPU and accepted the signed
NVIDIA driver but left the display device at Code 43. The working fix was to
attach [`guest/acpi/ssdt-battery.dsl`](guest/acpi/ssdt-battery.dsl) to QEMU with
`-acpitable` and then fully shut down and start the VM.

This makes Windows enumerate `ACPI\PNP0C0A`, after which the RTX 5060 reports
Code 0, the driver stays running, and `nvidia-smi` sees 8151 MiB of VRAM. A
normal guest reboot is not enough after changing attached ACPI tables.

## Order of setup

1. Read [docs/host-setup.md](docs/host-setup.md) and enable IOMMU in UEFI.
2. Run `scripts/check-vfio-host.sh` and verify that the whole target GPU group
   contains only devices intended for the VM.
3. Install the example files from `host/`, adapting all PCI and platform
   details, then rebuild the initramfs and reboot.
4. Follow [docs/guest-setup.md](docs/guest-setup.md) to create the Windows VM
   from `guest/windows-gaming.example.xml`.
5. Install the matching Looking Glass IDD and IVSHMEM package in Windows.
6. Install the Looking Glass client on Linux and start the VM before starting
   the client.

## Included examples

| Path | Purpose |
| --- | --- |
| `host/modprobe.d/vfio-pci.conf` | Permanently binds the NVIDIA functions to `vfio-pci` |
| `host/mkinitcpio.conf.d/vfio.conf` | Loads VFIO early enough to beat the GPU driver |
| `host/limine-entry-tool.d/vfio.conf` | AMD IOMMU and passthrough kernel arguments |
| `host/tmpfiles.d/looking-glass.conf.example` | Optional shared-memory ownership |
| `guest/windows-gaming.example.xml` | Sanitized libvirt definition matching the working VM |
| `guest/acpi/ssdt-battery.dsl` | Virtual battery SSDT required to avoid RTX 5060 mobile Code 43 |
| `scripts/check-vfio-host.sh` | Read-only host and IOMMU diagnostics |

The repository intentionally does not contain GPU VBIOS images, firmware table
dumps, ACPI AML binaries, Windows ISOs, guest images, host UUIDs, MAC addresses,
or private DMI values.

## Important limitations

This laptop needs a model-specific, experimental ACPI shutdown workaround when
the dGPU stays permanently bound to `vfio-pci`. That work is maintained in the
separate [omen-acpi repository](https://github.com/WoofahRayetCode/omen-acpi),
not embedded here. It is limited to the exact `8E35` board / `F.13` BIOS baseline
unless its own documented opt-in checks pass. See
[docs/omen-acpi.md](docs/omen-acpi.md).

The supplied VM currently uses direct `/dev/shm` IVSHMEM. Looking Glass
recommends the `kvmfr` kernel module when available because it can avoid an
extra frame copy. The direct shared-memory variant remains useful as a simpler
base and is what is running on this laptop.

The measured 80 W guest ceiling is the static power budget exposed by the
firmware while the GPU is owned by VFIO. The higher 115 W maximum normally
depends on HP platform/NVPCF control and Dynamic Boost, which is not currently
exported into this VM. See the power checks in
[docs/troubleshooting.md](docs/troubleshooting.md).

See [docs/troubleshooting.md](docs/troubleshooting.md) before changing IOMMU
grouping, firmware, VFIO binding, or shared-memory permissions.
