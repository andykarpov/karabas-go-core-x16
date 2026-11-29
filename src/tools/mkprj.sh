#!/bin/bash
# The XST source list of a board: karabas_<board>.prj = the machine (x16.prj), the board glue of
# rtl/karabas, the modules of karabas-go-modules (tools/board_modules.prj), the top. In git; run after a
# change of the lists.
set -e
cd "$(dirname "$0")/.."
GLUE="x16_sdram x16_vram_sram x16_hid x16_rtc x16_sd_card x16_cart_ld x16_nvram"
for b in minig; do
	{ cat x16.prj
	  for g in $GLUE; do echo "verilog work \"rtl/karabas/$g.v\""; done
	  echo 'vhdl work "rtl/karabas/i2s_transceiver.vhd"'
	  cat tools/board_modules.prj
	  echo "verilog work \"rtl/karabas_${b}_top.v\""
	} > karabas_$b.prj
done
if [ -f tools/mktops.py ]; then python3 tools/mktops.py > /dev/null; fi
