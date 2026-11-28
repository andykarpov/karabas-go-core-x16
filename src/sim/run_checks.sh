#!/bin/bash
# The checks of the machine with own test ROMs (sim/tests/*.s, cc65): about 2 minutes.
#   vram   whole bytes, FX 4-bit nibble writes, the read right after a nibble write (SRAM shim)
#   video  a layer 0 bitmap against the palette, with nibble writes going on (the shim's busy)
#   via    VIA T2 counts CPU cycles;   psg  VERA PSG 1000 Hz;   ym  YM2151 440 Hz
# Runs from src/.
set -e
cd "$(dirname "$0")/.."
B=sim/build
mkdir -p $B
for t in vram video via psg ym; do cl65 -t none -C sim/tests/rom.cfg -o $B/$t.rom sim/tests/$t.s; done
fail=0
run() { local name=$1; shift; echo "JOB-STAGE: $name"; "$@" 2>/dev/null; }
D=$(NOYM=1 run vram sim/run_sim.sh --rom $B/vram.rom --frames 2 --dump 800300:b@1 | grep dump)
python3 -I sim/check.py bytes "$D" "00 12 34 56 78 9a bc de f0 35 aa" || fail=1
NOYM=1 run video sim/run_sim.sh --rom $B/video.rom --frames 7 --ppm $B/video --every 6 > /dev/null
python3 -I sim/check.py video $B/video_006.ppm || fail=1
D=$(NOYM=1 run via sim/run_sim.sh --rom $B/via.rom --frames 1 --dump 800300:3@0 | grep dump)
python3 -I sim/check.py bytes "$D" "90 00 aa" || fail=1
NOYM=1 run psg sim/run_sim.sh --rom $B/psg.rom --frames 4 --wav $B/psg.wav > /dev/null
python3 -I sim/check.py tone $B/psg.wav 999.9 0 || fail=1
run ym sim/run_sim.sh --rom $B/ym.rom --frames 5 --wav $B/ym.wav > /dev/null
python3 -I sim/check.py tone $B/ym.wav 440 0 || fail=1
[ $fail = 0 ] && echo "ALL PASS" || { echo "FAILED"; exit 1; }
