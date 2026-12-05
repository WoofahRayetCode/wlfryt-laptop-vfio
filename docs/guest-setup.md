# Windows guest and Looking Glass setup

The supplied XML mirrors the currently working VM but replaces local storage
paths and omits generated UUID and MAC values.

## 1. Customize the libvirt example

Copy `guest/windows-gaming.example.xml` to a working file. Review these values:

- storage paths and size;
- GPU BDF and audio BDF;
- firmware and OVMF paths on the host distribution;
- `cputune` CPU sets;
- RAM and vCPU count;
- optional VBIOS ROM and battery SSDT paths;
- network mode and SPICE listen address.

Remove the VBIOS `<rom>` element unless the guest needs a host-extracted ROM.
Do not redistribute a vendor VBIOS, and never use a ROM from a different board.
If the passed GPU works without one, prefer the simpler layout.

The reference RTX 5060 guest requires the virtual battery table to avoid
Windows NVIDIA Code 43. Keep the two `<qemu:arg>` ACPI lines after adapting the
AML path. The XML can be validated before defining it:

```bash
virt-xml-validate guest/windows-gaming.example.xml domain
```

Create the disk and define the VM:

```bash
qemu-img create -f qcow2 /var/lib/libvirt/images/windows-gaming.qcow2 500G
virsh -c qemu:///system define /path/to/edited-windows-gaming.xml
```

If `virt-manager` is used, import the XML and reconnect ISO paths through its
storage UI.

## 2. Install Windows

The reference guest uses Windows 11, UEFI Secure Boot, TPM 2.0, and a VirtIO-SCSI
system disk. Attach a Windows installation ISO, then attach a VirtIO Windows
driver ISO for the storage and guest-agent drivers.

Install Windows as a normal UEFI guest. SPICE plus the temporary Cirrus display
provide a console for installation and driver recovery. The NVIDIA driver will
install after both passed PCI functions are present.

## 3. Install guest components

Install in Windows:

1. VirtIO guest drivers as appropriate for the virtualized devices.
2. The NVIDIA notebook driver for the passed GPU.
3. The matching Looking Glass release's Windows IDD installer.
4. Its IVSHMEM driver when the installer reports that one is absent.
5. The QEMU guest agent if it is not installed by the VirtIO package.

Use the Looking Glass IDD instead of running a second legacy host service.
The Linux client and Windows IDD must be from the same release. This reference
currently uses B8-rc1 on both sides.

## 4. IVSHMEM and permissions

The 128 MiB region is deliberately larger than the 32 MiB Looking Glass
minimum for 1920x1200. The larger size was selected for flexibility; it only
reserves host RAM and does not itself improve FPS. Recalculate the value for
the guest's maximum resolution using the current Looking Glass documentation.

The libvirt XML contains:

```xml
<shmem name="looking-glass">
  <model type="ivshmem-plain"/>
  <size unit="MiB">128</size>
</shmem>
```

After starting the VM, verify:

```bash
stat /dev/shm/looking-glass
```

The logged-in Looking Glass user must have read/write access. On this host the
file is owned by the libvirt QEMU user and group `kvm`, and the desktop user is
a member of `kvm`. If direct permission setup is needed, adapt
`host/tmpfiles.d/looking-glass.conf.example` with the real Linux user and run:

```bash
sudo systemd-tmpfiles --create /etc/tmpfiles.d/10-looking-glass.conf
```

Stop the VM before changing shared-memory size. If necessary, stop QEMU and
remove the stale `/dev/shm/looking-glass` file so libvirt can recreate it with
the new size.

## 5. Client

Install the Looking Glass client for the chosen release, then copy the supplied
preferences if desired:

```bash
install -D -m 0644 guest/looking-glass-client.ini \
  "$HOME/.config/looking-glass/client.ini"
looking-glass-client
```

`guest/looking-glass-client.ini` enables guest-resolution pinning and capture
on focus, with normal mouse mode and non-automatic keyboard capture.

The client uses `/dev/shm/looking-glass` by default when no `kvmfr` device is
available. If the location differs:

```bash
looking-glass-client -f /path/to/shared-memory-file
```

## Battery table for the mobile NVIDIA driver

`guest/acpi/ssdt-battery.dsl` defines the synthetic control-method battery that
the reference Windows mobile NVIDIA driver expects. The table places
`\_SB.PCI0.BAT0` at ACPI ID `PNP0C0A` and implements `_STA`, `_CIF`, and `_BST`.
The `_CIF` method is an observed compatibility workaround rather than a
standards-compliant battery interface, so keep its shape unchanged when testing
this exact RTX 5060 setup.

Compile it on the host:

```bash
cd guest/acpi
iasl -sa ssdt-battery.dsl
```

Update the `<qemu:arg>` path in the VM definition to the resulting
`ssdt-battery.aml`, then fully shut down and start the VM. A guest reboot alone
does not add newly attached ACPI tables.

Verify the guest sees the battery and GPU:

```powershell
Get-PnpDevice -PresentOnly |
  Where-Object { $_.Class -eq 'Battery' -or $_.FriendlyName -match 'RTX 5060' }

nvidia-smi
```

Both devices should report `Status: OK`.
