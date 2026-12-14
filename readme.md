

# MiSTer Tandy Color Computer 2 (CoCo2)  and Dragon 32

Originally started by:

https://github.com/pcornier/coco2

Completeted by dshadoff, alanswx,  pcornier, shodge12, and theflynn49.
Regression tests by Kathleen.

### Tandy Color 2

This core implements a Tandy Color Computer 2 (CoCo2) including:
 * 64k Memory
 * 2 Analog Joysticks (with a swap feature)
 * Cassette Loading/Saving
 * Sound
 * Cartridge Support
 * Disk support

### Dragon 32 / 64

 * 32K Dragon32 or 64K Dragon64
 * 2 Analog Joysticks (with a swap feature)
 * Cassette Loading/Saving
 * Sound
 * Cartridge Support
 * Disk support

### Multi-Pak

Set **Multi-Pak** to On, then use **Multi-Pak Cartridges** to load plain
8 KiB or 16 KiB cartridge ROMs into slots 1 to 3. The disk controller and
its ROM are in slot 4. At reset, slot 4 is selected.

The register at `$FF7F` selects the slots. Bits 5-4 select the slot for ROM
and CART (CTS). Bits 1-0 select the slot for cartridge I/O (SCS). The
register numbers the slots 0 to 3. For example, `$30` keeps the disk ROM
and selects slot 1 for I/O. `$33` selects the disk controller for both.
Only the disk controller answers cartridge I/O. Slots 1 to 3 supply only
ROM and CART, except for the SuperSprite FM+ in slot 1.

### SuperSprite FM+

With **Multi-Pak** On, set **Slot 1 SuperSprite FM+** to On in the
Multi-Pak menu. Slot 1 then holds a V9958 with 128 KiB of VRAM. Its four
ports are at `$FF58`-`$FF5B` when SCS selects slot 1. Write 0 to `$FF7E`,
or to `$FF5E` with SCS on slot 1, to show the V9958 picture. Write 1 to
go back to the Dragon picture. The core starts with the Dragon picture.
The V9958 interrupt goes to NMI.

**Display** in the Multi-Pak menu selects the picture. **Automatic**
lets the software select it with the switch above. **Dragon** and
**SuperSprite** override the software. The override changes only the
video output. When you set **Automatic** again, the picture that the
software selected comes back.

The CPU cannot wait for the V9958. The core sends each port access early
in the CPU cycle, so that a read returns before E falls.

The YM2413 (FM) takes the register address at `$FF56` and the data at
`$FF57`. The YM2149 (PSG) takes the register address at `$FF5C` and
reads or writes the data at `$FF5D`. Both need SCS on slot 1. The core
mixes both chips with the Dragon sound. PSG ports A and B read the
joysticks. FM writes wait in a 16-entry queue, so software can write
the YM2413 faster than the chip accepts.

The VDP in `rtl/ssfm/vdp` is the ESE VDP from MSX_MiSTer. IKAOPLL and
JT49 in `rtl/ssfm/sound` also come from MSX_MiSTer. Their licenses and
source headers hold the copyright and redistribution terms.

### CPU

The OSD option CPU selects a Motorola 6809 or a Hitachi 6309. The machine resets when you change it.

The 6309 mode adds the 6309 registers (E, F, W, Q, V, MD), its instructions, its index modes, emulation and native modes, and the traps for illegal op-codes and division by zero. Bus cycles follow the XRoar 6309 emulation. In 6809 mode the CPU works as before, with one exception: SWI now takes 19 cycles, as on a real 6809, instead of 20.

### ROMS

This core needs ROMS, that you may build from files you find easely on colorcomputerarchive (or elsewhere)

 * boot0.rom : 16k (CoCo2) : concatenation of extbas11.rom and bas12.rom, in this order.
 * boot1.rom : 16k (Dragon32) : copy of d32.rom
 * boot2.rom : 32k (Dragon64) concatenation of d64rom1.rom and d64rom2.rom in this order.
 * boot3.rom : 24k (Disk drivers) concatenation of disk11.rom, sdose8.rom (for D32) and sdose8.rom (for D64) again in this order.

You may use other components, these are just the ones we use to run the regression tests. You need to respect the location of the rom in the boot files, like you would respect the location of a rom chip on a motherboard.

Once you collected the needed files, you may run theses commands on your MiSTer to build the bootX.rom files :

 * cat extbas11.rom bas12.rom > /media/fat/games/CoCo2/boot0.rom
 * cp d32.rom  /media/fat/games/CoCo2/boot1.rom 
 * cat d64rom1.rom d64rom2.rom > /media/fat/games/CoCo2/boot2.rom
 * cat disk11.rom sdose8.rom sdose8.rom > /media/fat/games/CoCo2/boot3.rom

![Coco2 running on the AX309](photo.jpg)

*Coco 2 running on a AX309 board*
