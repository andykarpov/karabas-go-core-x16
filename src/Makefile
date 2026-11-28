# Commander X16 core for Karabas Go / Mini / Mini G (ISE 14.7, XST).
#   make x16-xst      the machine alone (x16_machine, -iobuf NO): size / Fmax
#   make x16-report   LUT / FF / RAMB16 / DSP48 / Fmax of x16.syr
# rtl/sv2v/ comes from tools/sv2v.sh (run it after a change of the SystemVerilog sources).
# The board targets (make minig ...) come with Ф2.
ISE_SETTINGS ?= /opt/Xilinx/14.7/ISE_DS/settings64.sh
XIL = source $(ISE_SETTINGS) > /dev/null; nice -n 19
SHELL = /bin/bash
.SHELLFLAGS = -e -o pipefail -c

prj_src = $(shell sed -n 's/^[a-z]* [a-z0-9_]* "\(.*\)"/\1/p' $(1) 2>/dev/null)

.NOTPARALLEL:

x16.ngc: x16.prj x16.xst $(call prj_src,x16.prj) rtl/vera/palette_ram.mem
	mkdir -p xst/projnav.tmp
	$(XIL) xst -intstyle ise -ifn x16.xst -ofn x16.syr

x16-xst: x16.ngc

x16-report:
	@sed -n '/Device utilization summary/,/Partition Resource Summary/p' x16.syr | grep -E "Number of (Slice Registers|Slice LUTs|Block RAM/FIFO|DSP48)"
	@grep -E "Minimum period|Maximum output required|Minimum input arrival" x16.syr | sort -u | head -6

.PHONY: x16-xst x16-report
