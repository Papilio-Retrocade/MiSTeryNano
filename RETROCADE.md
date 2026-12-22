# MiSTeryNano (Atari ST/STE) on the Papilio Retrocade

This is the Atari ST/STE core from [MiSTle-Dev/MiSTeryNano](https://github.com/MiSTle-Dev/MiSTeryNano)
ported to the **Papilio Retrocade** (Tang Primer 20K, GW2A-18C, with a 16-bit MiSTer SDRAM module and
an ESP32-S3 running [FPGA Companion](https://github.com/Papilio-Retrocade/FPGA-Companion)).
HDMI video and sound, the SD card, the OSD menu and the keyboard, mouse and gamepads all go through
FPGA Companion, as on the Tang Nano 20K.

## Status: first release, lightly tested

Tested on a real Retrocade on Dec 17, 2026:

- The core loads into the FPGA, Companion finds it and shows its menu ("MiSTeryNano").
- **EmuTOS boots to the desktop on HDMI**, with the OSD on top.
- A floppy image can be uploaded and mounted in drive A (the log shows it inserted).
- The OSD's Cold Boot works.

**Not tested yet:** reading a floppy from inside the ST (the mount works, a read was not seen),
running software, the ACSI hard disk, the blitter, STE mode, keyboard, mouse, joysticks and HDMI sound.
It was loaded into the FPGA's RAM only, not stored in the FPGA's flash. Please report what you find.

## What is in this release

| File | What it is |
|---|---|
| `atarist_retrocade.bin` | The FPGA bitstream (GW2A-18C, 907,418 bytes), built with Gowin 1.9.11.03 from this repository's `retrocade-atarist-port` branch (the same sources as the merged code, apart from the IDE project file). |
| `etos256us.img` | **EmuTOS 1.4**, 256 KB, US version, the default ROM. |
| `EMUTOS-LICENSE.txt` | EmuTOS's licence text (GPL version 2). |

## EmuTOS is the default; Atari's TOS is not included

[EmuTOS](https://emutos.sourceforge.io/) is a free replacement for the Atari ST's operating system,
written from scratch (there is no Atari code in it) and released under the GNU General Public License,
version 2. It is why this release can be shared. The source code for the EmuTOS version shipped here is
at <https://sourceforge.net/projects/emutos/files/emutos/1.4/emutos-src-1.4.tar.gz>.

**Atari's own TOS ROMs (TOS 1.04, 2.06, 4.04 and so on) are still copyrighted and are not part of this
release.** See "Using your own TOS" below.

## Where the TOS images live in the flash

The Tang's flash chip is 8 MB (read from the board: JEDEC ID `0x0B4017`). The TOS images
are at the upstream MiSTeryNano addresses starting at `0x100000`. The core bitstream is under 1 MB at `0x000000`
and the other cores' ROMs sit above these slots (full map: `retrocade-hardware/flash-memory-map.md` in papilio-works):

| Address | TOS slot |
|---|---|
| `0x100000` | Primary ST TOS |
| `0x140000` | Primary STE TOS |
| `0x180000` | Secondary ST TOS |
| `0x1C0000` | Secondary STE TOS |

Each slot is 256 KB. The slot used is chosen in the OSD: System, TOS Slot. In ST mode the core reads the
ST address, in STE mode the STE address. The 256 KB EmuTOS image works for both, so for EmuTOS write it to
the primary ST and STE slots.

## Setting it up

You need a Retrocade running FPGA Companion (tested with v2.2.8) and the resident loader (Papilio ESP
Bootloader **v0.1.4 or newer**, which has the flash write used below), on your WiFi.
Replace `BOARD_IP` with your board's address (FPGA Companion prints it in the OSD title).

**1. Put EmuTOS in the flash** (one time; it survives core changes):

```
curl -X POST http://BOARD_IP:3232/goto-loader
# wait a few seconds for the board to come back in the loader, then:
curl -X POST "http://BOARD_IP:3232/fpga-flash-write?addr=0x100000" --data-binary @etos256us.img
curl -X POST "http://BOARD_IP:3232/fpga-flash-write?addr=0x140000" --data-binary @etos256us.img
curl -X POST http://BOARD_IP:3232/resume
```

Each write answers "Wrote 262144 bytes at ..., verified." The loader only accepts 4 KB aligned addresses
from its data-flash floor: `0x200000` in loader v0.1.4, `0x100000` in the release that follows the lowered-floor change
(papilio-esp-bootloader PR). **With v0.1.4 these slots cannot be written by curl; use the Board Recovery page's BIOS folder
install once the newer loader is out.** The slots do not overlap the C64 DOS ROMs at `0x200000`.

**2. Load the core.** With the Papilio Loader app (Saved Files Library, or the FPGA tab), program
`atarist_retrocade.bin` to the FPGA. This is how it was tested, to the FPGA's RAM (the Loader's `sram`
target); to keep it after a power cycle, program it to the flash like any other Retrocade core, which
has not been tried with this core yet.

**3. Floppies.** Put `.st` images on the SD card (in the Tang Primer 20K's slot), open the OSD (the
Menu button on a gamepad, or F12), and choose the image under **Disk A:**. You can also upload one over
WiFi with FPGA Companion: `curl -X POST "http://BOARD_IP:3232/rom-load?name=game.st" --data-binary @game.st`
saves it to `/roms` on the card and mounts it in drive A. Disk images in `.msa` format have to be
converted to `.st` first (`journey/` in the papilio-works repository has a small converter).

## Using your own TOS

If you own a real Atari ST/STE or a TOS ROM licence, you can use that TOS instead of EmuTOS or alongside it
in the secondary slot. Dump the ROM from your machine to a file (256 KB for TOS 2.x and EmuTOS, 192 KB for the TOS 1.x
ROMs) and write it as it is, starting at the slot's address, the same way upstream's guide does
(each slot has 256 KB of room). For example:

```
curl -X POST "http://BOARD_IP:3232/fpga-flash-write?addr=0x380000" --data-binary @mytos104.img   # secondary ST slot
curl -X POST "http://BOARD_IP:3232/fpga-flash-write?addr=0x3C0000" --data-binary @mytos206.img   # secondary STE slot
```

Then pick **TOS Slot: secondary** in the OSD. Use a STE-capable TOS (2.0x) for the STE slots. Do not share
the ROM files. Upstream MiSTeryNano's notes on which TOS versions work are in its
[installation guide](INSTALLATION_WINDOWS.md).

## Hardware notes

- The SDRAM chip select is on **L14**, and the SDRAM clock enable pin is not used, as in the Retrocade C64
  port. The Retrocade v1.5 schematic and hardware README list the chip select as T9 and a CKE pin on B14;
  those two entries are wrong for this core (an earlier C64 build using T9 produced no HDMI).
- The Retrocade has no DB9 joystick ports and no MIDI hardware, so joysticks come from USB or Bluetooth
  gamepads through FPGA Companion and MIDI is not connected.
- Timing: the build meets 32 MHz (32.18 MHz reached); logic usage is 98%, so the device is nearly full.

## Building it yourself

Gowin IDE 1.9.11.03 (the free Education edition is enough). From the `src` folder:

```
gw_sh build_retrocade.tcl
```

The bitstream is `src/impl/pnr/atarist_retrocade.bin`. The IDE project is `src/atarist_retrocade.gprj`.
The Retrocade files are in `src/tang/retrocade/` (top level, pins, timing). The SDRAM controller is upstream's
(`src/tang/primer25k/sdram.v`), and the TOS location is set by the `TOS_FLASH_BASE` parameter in
`src/misterynano.sv` (the Retrocade top sets `3'b011`).
