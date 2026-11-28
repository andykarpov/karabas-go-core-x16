# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

A Commander X16 core (65C816 or 65C02 at 8 MHz, VERA, YM2151, two 65C22 VIAs, SMC, RTC, 2 MB banked RAM, cartridges, two 16550 UARTs) for the Karabas Go, Mini and Mini G boards: Xilinx Spartan-6 XC6SLX25, ISE 14.7 (XST).

Status: started 2026-11-28, Ф0 in progress. Docs, in Russian: `docs/PLAN.md` (research, decisions, architecture, phases), `docs/BACKLOG.md`. Follow the phases; record a changed decision in PLAN.md. The repo is public (user, 2026-11-28).

Sources: machine glue of [vinej/X16_Mister](https://github.com/vinej/X16_Mister) 3a22474 (MIT), VERA of [X16Community/vera-module](https://github.com/X16Community/vera-module) 6e8bea6 (MIT, upstream, not vinej's patched copy), P65C816 (srg320, SNES_MiSTer, GPL-3), mj65c02 (MIT), IKAOPM (BSD-2). Imported files keep their content; changed lines are marked `karabas:`. The core is GPL v3 (`LICENSE`).

- **Never commit the X16 ROM** (`rom.bin`, any `.hex` / `.mif` of it, test frames that embed it are fine): its KERNAL / BASIC are licensed to the X16 project only. The user loads his own `rom.bin` through an FL slot. Local copies for tests live outside the repo (`~/Downloads/karabas-sd-x16`).
- Do not use the X16 logo (VERA README).
- Not taken from vinej: the VERA2 bitmap layer (backlog), MiSTer `sys/`, `sd_card.sv`, PLL / SDRAM IP.

Memory map (PLAN.md): VRAM alone in the board SRAM (a 100 MHz shim: one 32-bit word = two 16-bit accesses per 25 MHz VERA clock, read-modify-write for nibble writes); all CPU memory (ROM, low RAM, banked RAM, cartridges) in the SDRAM without CPU stalls.

## Rules of the core

The rules of the other karabas-go cores apply: standard video timing with syncs always present, `FT_CLK_OUT` about 8 MHz on Mini / Mini G, Go `FDC_*` outputs 0, Mini / Mini G drive T3 (`FLASH_CS_N`), OSD switch index = item position unless `"index"`, an OSD value shows 10 characters at most, FL slots 0..7 only, Verilog-2001 / VHDL-93 for XST (`sv2v` for SV), imported code marked `karabas:`, F12 = reset.

- `karabas-go-modules` is shared with other sessions: change it only in a git worktree, PR there, then move the submodule.
- Tests run in seconds; simulations of minutes only after asking. Start builds / sims with `job run "<name>" -- <cmd>`.
- Before a step that needs the board or the HDMI capture, tell the user; capture frames only after a yes; bench only through `hwq`; ask before a firmware flash.
- One branch per phase of `docs/PLAN.md`, one PR at its end.
- The base set of every board top: audio peaks to the MCU, the ADC (PCM1808) in the mix, FT_CLK_OUT, MIDI_TX (a 16550 UART). The X16 has no tape: no tape item.
- Heavy builds: Mini G only while working on one feature, all boards for a release; map with cost table 2 first; `nice -n 19`, one build at a time.

## Memory

The Claude Code memory of this repo is shared with all karabas-go repos: `~/.claude/projects/<this project>/memory` is a symlink to `../karabas-go-notes` (private repo `andykarpov/karabas-go-notes`, `link.sh` there makes the links). Its `MEMORY.md` is split by repo; commit and push it after every memory change. This core: `x16-core.md` (decisions, state), `x16-survey.md` (the study).
