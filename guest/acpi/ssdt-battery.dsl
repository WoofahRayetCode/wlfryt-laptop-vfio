DefinitionBlock ("", "SSDT", 2, "KVM", "BATTERY", 0x00000001)
{
    Scope (\_SB)
    {
        Device (BAT0)
        {
            Name (_HID, EisaId ("PNP0C0A"))
            Name (_UID, Zero)

            Method (_STA, 0, NotSerialized)
            {
                Return (0x1F)
            }

            Method (_BIF, 0, NotSerialized)
            {
                Return (Package (0x0D)
                {
                    Zero,
                    0xC350,
                    0xC350,
                    One,
                    0x32C8,
                    0x01F4,
                    0xFA,
                    0x64,
                    0x64,
                    "Virtual Battery",
                    "0000",
                    "LION",
                    "KVM"
                })
            }

            Method (_BST, 0, NotSerialized)
            {
                Return (Package (0x04)
                {
                    Zero,
                    Zero,
                    0xC350,
                    0x32C8
                })
            }
        }
    }
}
