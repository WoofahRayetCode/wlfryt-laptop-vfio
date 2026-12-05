# Reference hardware

These values describe the host on which this configuration was captured. Do not
assume another product with the same marketing name has the same PCI topology.

## System

| Item | Reference value |
| --- | --- |
| Product | HP OMEN Gaming Laptop `16-ap0xxx` |
| Product SKU | `BP1Q1UA#ABA` |
| Board | HP `8E35` |
| BIOS vendor/version | AMI `F.13` |
| Display | 1920x1200, approximately 144 Hz |
| Installed RAM | 32 GiB |
| VM allocation | 16 GiB |

## CPU and graphics

| Component | Details |
| --- | --- |
| CPU | AMD Ryzen 9 8940HX |
| Physical / logical CPUs | 16 / 32 |
| Base/max observed frequency | 421 MHz / 5.386 GHz |
| Virtualization | AMD-V, SVM, NPT and nested-paging capable |
| Integrated GPU | AMD Radeon 610M, PCI ID `1002:164e`; remains on `amdgpu` |
| Discrete GPU | NVIDIA RTX 5060 Max-Q, `GB206M`, PCI IDs `10de:2d19` and `10de:22eb`; assigned to `vfio-pci` |

The Windows VM receives 16 logical vCPUs arranged as 8 guest cores with two
threads each. The working configuration pins each guest vCPU to one host
physical core and its SMT sibling, while QEMU emulator threads use the other
eight cores. Recalculate these sets if the host topology differs.

## Storage and networking

| Device | Details |
| --- | --- |
| Primary NVMe | Samsung PM9C1a, 1 TB |
| Secondary NVMe | Sabrent Rocket Q4, 2 TB |
| Ethernet | Realtek RTL8111/8168/8211/8411 |
| Wi-Fi / Bluetooth | MediaTek MT7922 / RZ616, Wi-Fi 6E and Bluetooth 5.3 |
| Host filesystem | Btrfs |
| Guest system disk | qcow2 on the secondary NVMe |

## PCI and IOMMU layout

Only the relevant isolated GPU group is reproduced here:

```text
IOMMU group 15
  0000:01:00.0  10de:2d19  NVIDIA RTX 5060 Mobile
  0000:01:00.1  10de:22eb  NVIDIA HD Audio
```

The AMD GPU and its companion functions are in separate host-owned groups. The
laptop already provides clean dGPU isolation, so the working setup does **not**
use an ACS kernel patch or `pcie_acs_override`.

## Software at capture time

| Package | Version |
| --- | --- |
| CachyOS kernel | `7.3.7-2` |
| QEMU (`qemu-full`) | `11.1.4-1` |
| libvirt | `12.10.0-2.1` |
| virt-manager | `5.1.0-5` |
| EDK II OVMF | `202611-1` |
| swtpm | `0.10.2-2.1` |
| Looking Glass client | B8-rc1, built/installed locally |
| Looking Glass Windows IDD | B8-rc1 |

Rolling-release versions will continue changing. Match the Looking Glass host
client, guest IDD, and IVSHMEM installer to the same release rather than copying
the version numbers blindly.
