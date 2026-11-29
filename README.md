# Commander X16 core for Karabas Go / Mini / Mini G

[Русская версия](README.ru.md)

A Commander X16 compatible core for the Karabas Go board family (Xilinx Spartan-6 XC6SLX25). A port of [vinej/X16_Mister](https://github.com/vinej/X16_Mister) with the [VERA](https://github.com/X16Community/vera-module) of the X16 project and the board glue of [karabas-go-modules](https://github.com/andykarpov/karabas-go-modules).

| Board | Core file | Video | Sound |
|---|---|---|---|
| Karabas Go | `x16.kg` | VGA | I2S DAC (PCM5102), MIDI synth |
| Karabas Mini | `x16.kg` | HDMI | HDMI, analog output (sigma-delta), line in, MIDI synth |
| Karabas Mini G | `x16.kg` | HDMI | HDMI, I2S DAC, line in, MIDI synth |

The core file is in `src/`. **No X16 ROM is included**: its KERNAL and BASIC are licensed to the X16 project only. Take `rom.bin` from an official [x16-rom release](https://github.com/X16Community/x16-rom/releases) (R49 is the one checked) and put it on the SD card as `/x16/rom.bin`.

Status: checked on Mini G (R49: BASIC, keyboard, mouse, pads, clock, YM2151 + PSG + PCM, the SD card both ways, cartridges, the NVRAM file, MIDI). The Go and Mini builds have not been run on a board yet.

## Features

- **The machine:** 65C816 (or 65C02, OSD) at 8 MHz, 512 KB of ROM, 2 MB of banked RAM, two 65C22 VIAs, the SMC (PS/2 keyboard and mouse), the RTC (MCP7940N: the time of the board, the NVRAM in a file), SNES-style pads, two 16550 serial cards.
- **VERA:** the original VERA (48.0.1) with its 128 KB of video RAM: 640 x 480 VGA timing, layers, sprites, FX, the PSG and the PCM audio. The composite / RGB 15 kHz modes are not used (always 640 x 480).
- **Sound:** VERA (PSG + PCM) + YM2151 (IKAOPM) + the line input of the board (and its MIDI synth).
- **SD card,** chosen in the OSD: *Slot* — the second SD slot of the board on the SPI of VERA, as on the X16; *Image* — an image file (`.img`, FAT32) on the SD card of the firmware.
- **Cartridges:** an OSD item loads a cartridge into ROM banks 32–255 and restarts the machine into it: a raw ROM image (`.bin`) or a typed `.crt` made with `makecart` (its RAM banks are writable, not saved). *Cart banks: All RAM* makes all of banks 32–255 writable (the 3.5 MB "cartridge RAM" of the emulator).
- **NVRAM:** the settings of the KERNAL (the SRAM of the RTC) are kept in `/x16/saves/x16.sav`.
- **Serial:** UART 0 (`$9FE0`) to the ESP module of the board (OSD Wi-Fi: On), UART 1 (`$9FE8`, the MIDI card: 31250 baud) to the MIDI synth of the board.
- **The board:** the level meters of the front panel.

Not done: VERA2 (the extra layer of the MiSTer core), saving the RAM banks of a cartridge, the IEC port (no connector on the boards).

## Getting started

1. Copy `x16.kg` (one file for Go, Mini and Mini G) to the root of the SD card.
2. Put `rom.bin` (from the x16-rom release) in `/x16` on the SD card. For the *Image* mode put a FAT32 image (`.img`) there too.
3. Choose Commander X16 in the core menu. The ROM loads by itself; the machine starts at `READY.`

"Menu" is the Windows key of the keyboard. Type BASIC in lower case: Shift + letter gives the PETSCII graphics, as on the X16.

## OSD menu

| Item | Values | Hotkey |
|---|---|---|
| ROM | the X16 ROM (`/x16/rom.bin`, loaded at start) | |
| SD image | an image file `.img` (for SD card: Image) | |
| SD card | Slot (the SD slot of the board) / Image (the image file) | |
| CPU | 65C816 / 65C02 (restarts the machine) | |
| Wi-Fi | Off / On (UART 0 to the ESP module) | |
| Reset | resets the machine | F12 |
| Cartridge | a cartridge: `.crt` or a raw `.bin` (restarts the machine into it) | |
| Cart banks | By cart / All RAM | |
| Eject cart | removes the cartridge (the next reset boots BASIC) | |

## Building

Clone with `--recursive` (the `modules` submodule). ISE 14.7: `cd src && make` for all boards or `make minig` for one. The Mini and Go tops (and the timing part of their ucf) are made from the Mini G top by `src/tools/mktops.py`; `src/rtl/sv2v/x16_machine.v` from the SystemVerilog by `src/tools/sv2v.sh`.

Checks: `src/sim/run_checks.sh` (about 2 minutes): the machine in Verilator (the CPUs through `ghdl --synth`) running the test ROMs of `src/sim/tests` (VRAM on the SRAM shim, video, VIA timers, PSG, YM2151); `src/sim/tb_cart_ld.v` (iverilog): the cartridge loader. The plan and the design notes are in [docs/PLAN.md](docs/PLAN.md) (Russian), the backlog in [docs/BACKLOG.md](docs/BACKLOG.md).

## Licence

GPL v3 (see [LICENSE](LICENSE)). The imported parts keep their own licences: vinej/X16_Mister (MIT), VERA (MIT, Frank van den Hoef), IKAOPM (BSD-2), P65C816 of srg320 (GPL-3), mj65c02 of Michael Jørgensen (MIT).

Commander X16 is a trademark of its owners. This project is not affiliated with them.
