#!/bin/bash
# Converts the SystemVerilog of the machine (vinej glue in rtl/x16 + rtl/karabas/x16_machine.sv) to
# Verilog-2001 for XST with sv2v (/opt/sv2v/sv2v): rtl/sv2v/x16_machine.v (generated, in git: change
# the sources, with a "karabas:" comment, then run this). VERA, IKAOPM (Verilog) and the CPUs (VHDL)
# are read by XST directly.
set -e
cd "$(dirname "$0")/../rtl"
SV2V=${SV2V:-/opt/sv2v/sv2v}
X=x16
SRC="$X/via65c22.sv $X/smc_x16.sv $X/rtc_x16.sv $X/x16_serial_card.sv $X/ps2_to_smc_bridge.sv
     $X/x16_periph.sv $X/wai_shim.sv karabas/x16_machine.sv"
filter() { grep -v -E '^\s*$|Warning: Number literal|^ *[0-9]* \||^\s*\|' || true; }
rm -rf sv2v && mkdir sv2v
$SV2V --top=x16_machine $SRC -w sv2v/x16_machine.v 2>&1 | filter
wc -l sv2v/*.v
