# Commander X16 core for Karabas Go / Mini / Mini G

A Commander X16 compatible core for the Karabas Go board family (Xilinx Spartan-6 XC6SLX25): 65C816 or 65C02 at 8 MHz, VERA video and sound, YM2151, two 65C22 VIAs, SMC (PS/2 keyboard and mouse), RTC, 2 MB banked RAM, cartridges, SD card.

**Work in progress** (started 2026-11-28). The plan is in [docs/PLAN.md](docs/PLAN.md) (in Russian).

No X16 ROM is included: its KERNAL and BASIC are licensed to the X16 project. Use the `rom.bin` of an official [x16-rom](https://github.com/X16Community/x16-rom/releases) release.

Based on [vinej/X16_Mister](https://github.com/vinej/X16_Mister) (MIT), [VERA](https://github.com/X16Community/vera-module) (MIT, Frank van den Hoef), [IKAOPM](https://github.com/ika-musume/IKAOPM) (BSD-2), P65C816 of srg320 (GPL-3), mj65c02 of Michael Jørgensen (MIT), and [karabas-go-modules](https://github.com/andykarpov/karabas-go-modules).

Licence: GPL v3 (`LICENSE`); the imported parts keep their own licences.
