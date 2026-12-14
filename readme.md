# Dragon / CoCo2 core for MiSTer, with extensions

This is a fork of the official MiSTer CoCo2 core
(https://github.com/MiSTer-devel/CoCo2_MiSTer). It adds:

 * The Dragon 64 serial port (6551 ACIA) on the MiSTer UART
 * A Multi-Pak interface with three cartridge slots and the disk controller
 * The SuperSprite FM+ cartridge: V9958 video, YM2413 (FM) and YM2149 (PSG)
 * A Hitachi 6309 CPU option, and fixes to the 6809
 * The iMMUnity MMU with 2 MiB of RAM, for NitrOS-9 Level 2
 * An IDE hard disk for HDB-DOS, OS-9 and NitrOS-9

The official core does not include these changes. Send bug reports for
the extensions to this fork, not to the official core.

The original core was started by https://github.com/pcornier/coco2 and
completed by dshadoff, alanswx, pcornier, shodge12, and theflynn49.
Regression tests by Kathleen.

### Installation

Copy the newest `releases/CoCo2Plus_YYYYMMDD.rbf` to `/media/fat/_Computer`
on the MiSTer SD card. The file has its own name, so the official core
and its updates do not replace it. Both cores can stay installed.

The core uses the same ROM files and the same `games/CoCo2` folder as the
official core (see ROMS below). It also uses the same configuration file.
The new options are off in a configuration from the official core.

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

The Dragon is a PAL machine, so it does not show NTSC artifact colours.
With **Artifact** set to Auto (the default), the core shows artifact
colours on the CoCo 2 and not on the Dragon. Set it to On for an NTSC
Dragon, for example the Tano Dragon. Set it to Off for black and white
on both machines.

### Serial port (Dragon 64)

The Dragon 64 has a 6551 ACIA at `$FF04`-`$FF07`. The core connects it to
the MiSTer UART, with TX, RX, RTS, CTS and DTR. The ACIA clock is
1.8432 MHz, as on the real machine, so all 6551 baud rates work.

Select the UART mode and speed in the MiSTer main menu (UART mode). The
core header gives 300 to 19200 baud. Use MidiLink in modem mode to
connect to the internet, for example to a BBS with a terminal program.
Use RTS/CTS flow control above 2400 baud. With XON/XOFF a slow program
can lose characters, because the sender stops too late.

The ACIA interrupt goes to IRQ. On the CoCo2 and the Dragon 32 the serial
port is off.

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

### iMMUnity

Set **iMMUnity (2MB)** to On to add an iMMUnity memory board (by Jim
Brain). The machine resets when you change this option. The board gives
a CoCo 3 style MMU and 2 MiB of RAM, for NitrOS-9 Level 2 on the
Dragon 32/64 and the CoCo 2:

 * `$FF90` INIT0: bit 6 turns the MMU on, bit 3 pins `$FExx`, bit 7 = 0
   takes the vectors at `$FFE0`-`$FFFF` from board RAM.
 * `$FF91` INIT1: bit 0 selects task 0 or task 1.
 * `$FFA0`-`$FFA7` and `$FFA8`-`$FFAF`: the block for each 8 KiB page of
   task 0 and task 1. Blocks `$38`-`$3F` are the machine's own 64 KiB.

A reset turns the MMU off. The board RAM is in the MiSTer SDRAM, so this
option needs an SDRAM module. The behaviour follows the XRoar emulation.
NitrOS-9 has a Level 2 build for it (`recipes/immunity/dragon` for the
Dragon 64, `recipes/immunity/floppy` for the CoCo 2).

The `tests` folder has two test programs for the board on the DragonDOS
disk `MMUT.DSK`. Turn on iMMUnity, load the disk, then type
`LOAD"MMUTEST.BIN"` or `LOAD"SPEED.BIN"`, and then `EXEC`.

 * `MMUTEST.BIN` writes a pattern to 280 KiB of board RAM and then
   reads it back, at each SAM speed. It shows the number of bad bytes
   for each speed: `S=0000 A=0000 F=0000` is a pass.
 * `SPEED.BIN` counts loop passes during 50 video frames and shows the
   count in hex on the last line. Run it, then `POKE65495,0` (fast
   when the address is high) or `POKE65497,0` (fast), and run it again.

The results on a MiSTer DE10-Nano (12/2026):

| SAM speed | MMUTEST | SPEED | Ratio |
|---|---|---|---|
| Slow | 0 errors | `C67E` | 1.00 |
| Fast when the address is high (`POKE65495,0`) | 0 errors | `F820` | 1.25 |
| Fast (`POKE65497,0`) | 0 errors | `8D1C` | 2.00 |

In fast mode the count is more than 16 bits, so it shows `8D1C` for
`$18D1C`. The address-dependent mode is only 1.25 times faster here,
because the program runs at `$2000`. NitrOS-9 Level 2 with the iMMUnity
also starts and runs after each of the two POKEs.

To build the programs again, use lwasm with `--format=raw`. Then add the
9-byte DragonDOS header with load and exec address `$2000`.

### IDE hard disk (HDB-DOS, OS-9, NitrOS-9)

Set **Hard Disk (IDE)** to On. The option shows when the disk controller
is present (Cart Slot = Disk, or Multi-Pak On). Then:

 * **Load HDB-DOS ROM**: an 8 KiB HDB-DOS ROM for the Glenside IDE
   interface, built for your machine (Dragon 64, Dragon 32 or CoCo 2).
   It takes the place of the disk ROM. The machine does a cold start
   after the load.
 * **Mount Hard Disk**: a raw disk image of 512-byte sectors (`.IMG` or
   `.VHD`), the same format as the XRoar `ide` cartridge uses.

The MiSTer remembers both files and loads them when the core starts.

The interface is a Glenside-style IDE at `$FF50`-`$FF5F`, in the disk
controller slot (slot 4 with the Multi-Pak). `$FF50`-`$FF57` are the ATA
registers. `$FF58` latches the high byte of the 16-bit data register.
The floppy controller stays at `$FF40`-`$FF4F`, so OS-9 can still use
its floppy drives. The drive gives LBA addressing only, with no CHS
geometry. The NitrOS-9 driver `llide` and HDB-DOS work with it.

NitrOS-9 has a Dragon 64 recipe for this disk (`recipes/d64/ide`).

### CPU

The OSD option CPU selects a Motorola 6809 or a Hitachi 6309. The machine resets when you change it.

The 6309 mode adds the 6309 registers (E, F, W, Q, V, MD), its instructions, its index modes, emulation and native modes, and the traps for illegal op-codes and division by zero. Bus cycles follow the XRoar 6309 emulation. These fixes also apply in 6809 mode:

 * SWI takes 19 cycles, as on a real 6809, not 20.
 * SWI3 uses its own vector at `$FFF2`.
 * PSHS and PSHU with an empty register list take 5 cycles.
 * DAA sets V as a real 6809 does.

Tests compare the CPU with the XRoar 6809 and 6309 emulation, instruction
by instruction, with random programs.

### Porting to other FPGA boards

Each extension is a separate module with a plain bus interface. The
modules do not use the MiSTer framework (`sys/`), so you can use them on
other boards, for example SiDi128 or Senhor.

 * `rtl/mc6809i.v`: 6809/6309 CPU. The input `cpu6309` selects the CPU.
 * `rtl/mpi.sv`: Multi-Pak slot register at `$FF7F`.
 * `rtl/ide.sv`: Glenside IDE and one ATA disk. It uses a block device
   port (512-byte blocks) like the MiSTer `hps_io` disk interface.
 * `rtl/immunity.sv`: iMMUnity MMU. It needs an external RAM port for the
   2 MiB of board RAM (`rtl/sdram_arbiter.sv` shares the MiSTer SDRAM).
 * `rtl/ssfm/ssfm.sv`: SuperSprite FM+ (address decoder, video switch,
   V9958 in `ssfm_vdp.sv`, YM2413 and YM2149 in `ssfm_audio.sv`).
 * `rtl/gen_uart.v`: 6551 ACIA. `rtl/cegen.v` makes its 1.8432 MHz clock enable.
 * `rtl/dragoncoco.sv`: the machine. It connects the modules to the CPU bus.
 * `CoCo2.sv`: the MiSTer top level (OSD, video and audio output, UART pins).

Things to change on another board:

 * `rtl/ssfm/ssfm_pll.sv` uses the Cyclone V `altera_pll` to make the
   21.477 MHz V9958 clock from 50 MHz. Use the PLL of your FPGA.
 * The V9958 VRAM uses 128 KiB of block RAM. A smaller FPGA needs the
   VRAM in SDRAM.
 * `ssfm_audio.sv` divides the 57.272727 MHz system clock by 16 to get
   the 3.579545 MHz sound clock. Change the divider for another clock.
 * The timing constraints are in `CoCo2.sdc` and `rtl/mc6809i.sdc`. The
   6309 logic needs multicycle paths, because the CPU registers change
   only once in each E cycle.
 * The `altera_attribute` lines only mark synchronizers. Other tools
   ignore them.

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
