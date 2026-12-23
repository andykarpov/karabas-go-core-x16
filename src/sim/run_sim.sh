#!/bin/bash
# Verilator model of the X16 machine (sim/x16_sim_top.v): the CPUs (VHDL) through ghdl --synth to
# Verilog, the sv2v Verilog of the machine (rtl/sv2v/x16_machine.v: run tools/sv2v.sh after an SV
# change), VERA, IKAOPM, the SRAM shim; Verilator with sim/sim_x16.cpp. Runs from src/ (the palette
# $readmemh path is relative to it). Build in src/sim/build.
#   sim/run_sim.sh --rom ~/Documents/Projects/Retrocomp/ZX-Spectrum/karabas-files/karabas-sd-x16/rom.bin --frames 60 --ppm sim/build/boot --text
set -e
cd "$(dirname "$0")/.."
B=sim/build
mkdir -p $B/synth
C=rtl/cpu
P816="$C/p65c816/P65816_pkg.vhd $C/p65c816/BCDAdder.vhd $C/p65c816/AddSubBCD.vhd $C/p65c816/ALU.vhd $C/p65c816/AddrGen.vhd $C/p65c816/MCode.vhd $C/p65c816/P65C816.vhd $C/p65c816/p65c816_wrap.vhd"
M=$C/mj65c02
MJ="$M/datapath/alu.vhd $M/datapath/ar.vhd $M/datapath/hi.vhd $M/datapath/lo.vhd $M/datapath/mr.vhd $M/datapath/pc.vhd $M/datapath/sp.vhd $M/datapath/sr.vhd $M/datapath/xr.vhd $M/datapath/yr.vhd $M/datapath/zp.vhd $M/datapath/datapath.vhd $M/control/microcode_6502.vhd $M/control/microcode_65c02.vhd $M/control/control.vhd $M/cpu_65c02.vhd"
fix() { sed -E -e 's/\\reg /reg_q/g' -e 's/\bdo\b/do_o/g' "$1.tmp" > "$1" && rm "$1.tmp"; }
V1=$B/synth/p65c816_wrap.v
if [ ! -f $V1 ] || [ -n "$(find $P816 sim/run_sim.sh -newer $V1)" ]; then
	echo "JOB-STAGE: ghdl synth 65C816"
	mkdir -p $B/synth/816; rm -f $B/synth/816/*.cf
	ghdl --synth --std=08 -frelaxed -fsynopsys --workdir=$B/synth/816 --out=verilog $P816 -e p65c816_wrap > $V1.tmp 2> $B/synth/816.log \
		|| { grep -i error $B/synth/816.log | head; exit 1; }
	fix $V1
fi
V2=$B/synth/mj65c02_wrap.v
if [ ! -f $V2 ] || [ -n "$(find $MJ $M/mj65c02_wrap.vhd sim/run_sim.sh sim/prefix_modules.py -newer $V2)" ]; then
	echo "JOB-STAGE: ghdl synth 65C02"
	mkdir -p $B/synth/c02; rm -f $B/synth/c02/*.cf
	ghdl -a --std=93c -frelaxed -fsynopsys -fexplicit --workdir=$B/synth/c02 --work=mj65c02 $MJ 2> $B/synth/c02.log || { head $B/synth/c02.log; exit 1; }
	ghdl --synth --std=93c -frelaxed -fsynopsys -fexplicit --workdir=$B/synth/c02 -P$B/synth/c02 --out=verilog $M/mj65c02_wrap.vhd -e mj65c02_wrap > $V2.tmp 2>> $B/synth/c02.log \
		|| { grep -i error $B/synth/c02.log | head; exit 1; }
	fix $V2
	python3 -I sim/prefix_modules.py $V2 mj_ mj65c02_wrap
fi
VERA=$(for f in dpram reset_sync mult_accum sim/palette_ram sim/sprite_ram graphics/composer graphics/layer_line_buffer graphics/layer_renderer graphics/sprite_line_buffer graphics/sprite_renderer video/video_vga audio/audio_fifo audio/dacif audio/pcm audio/psg audio/audio spi/spictrl addr_data vram_if top; do echo rtl/vera/$f.v; done)
# NOYM=1: the YM2151 is a stub (the model is several times faster)
if [ -n "$NOYM" ]; then YMSRC=sim/ikaopm_stub.v; else YMSRC="rtl/ikaopm/IKAOPM.v $(ls rtl/ikaopm/IKAOPM_modules/*.v)"; fi
SRC="rtl/sv2v/x16_machine.v rtl/karabas/x16_vram_sram.v sim/x16_sim_top.v $VERA $YMSRC"
# CPU=816 (default): the 65C02 is a stub; CPU=both: both CPUs (much slower, the 65C02 microcode is a
# 90112-bit constant in the ghdl Verilog)
CPU=${CPU:-816}
if [ "$CPU" = "816" ]; then V2=sim/mj65c02_stub.v; O=obj816; else O=obj; fi
# PROF=1: a gprof build (--prof-cfuncs, -pg) in obj*prof
[ -n "$NOYM" ] && O=${O}noym
VX=""; MX=""
if [ -n "$PROF" ]; then O=${O}prof; VX="--prof-cfuncs -CFLAGS -pg -LDFLAGS -pg"; fi
BIN=$B/$O/Vx16_sim_top
if [ ! -x $BIN ] || [ -n "$(find $V1 $V2 $SRC sim/sim_x16.cpp -newer $BIN)" ]; then
	echo "JOB-STAGE: verilator"
	verilator -O3 --x-assign fast --x-initial fast -Wno-fatal -Wno-lint -Wno-style -Wno-MULTIDRIVEN --no-timing --savable --max-num-width 200000 \
		$VX --top-module x16_sim_top -Mdir $B/$O --cc $SRC $V1 $V2 --exe $PWD/sim/sim_x16.cpp -o Vx16_sim_top \
		> $B/verilator.log 2>&1 || { tail -30 $B/verilator.log; exit 1; }
	nice -n 19 make -s -j3 -C $B/$O -f Vx16_sim_top.mk OPT_FAST="-O2 -march=native" > $B/make.log 2>&1 || { tail -30 $B/make.log; exit 1; }
fi
echo "JOB-STAGE: sim"
exec $BIN "$@"
