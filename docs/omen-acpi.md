# HP Omen ACPI shutdown workaround

The reference laptop remains on an experimental boot entry named
`OMEN ACPI: S5 + VFIO`. It is created and validated by the separate
[omen-acpi toolkit](https://github.com/WoofahRayetCode/omen-acpi).

## Why it exists

With the NVIDIA GPU permanently bound to `vfio-pci`, the Linux NVIDIA driver is
not running to re-arm a firmware `NVDE` guard. The Omen firmware's normal S5
transition can therefore skip the discrete-GPU power-down path, leaving the
chassis warm after shutdown.

The toolkit's `s5-vfio` variant sets the existing `NVDE` guard before invoking
the firmware's existing S5 `_PS3` route. It does not flash firmware or bypass
the ACPI power-resource guard chain.

## Scope and risk

The published result applies to:

- `OMEN Gaming Laptop 16-ap0xxx`
- board `8E35`
- BIOS `F.13`
- GB206M RTX 5060 Max-Q permanently bound to `vfio-pci`

It is an experimental observation on one matching hardware family, not proof
for another board, BIOS, CPU, or GPU. Use the toolkit's status, validation,
stock recovery, and opt-in checks instead of copying its AML file.

The current boot reports:

```text
omen_acpi.variant=s5-vfio
```

If a machine shuts down normally without this workaround, it does not need the
extra ACPI entry. Test only against the toolkit's documented recovery process.

## Safe separation

VFIO, Looking Glass, and the Omen ACPI workaround are separate layers:

1. VFIO controls PCI ownership.
2. Looking Glass controls guest display and input transport.
3. `omen-acpi` addresses this laptop's host S5 shutdown behavior.

Keep that separation when adapting this repository. Do not carry the
`omen_acpi.variant=s5-vfio` kernel argument or a generated DSDT to another
machine.
