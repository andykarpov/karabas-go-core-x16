# Commander X16 core for Karabas Go / Mini / Mini G (ISE 14.7, XST).
#   make              all boards (minig mini go), one at a time
#   make minig        a board: <board>-xst (.ngc), <board>-impl (.bin), <board>-core (.kg)
#   make minig-report LUTs, slices, block RAMs and the timing result of the last build
#   make x16-xst      the machine alone (x16_machine, -iobuf NO): size / Fmax
#   make x16-report   LUT / FF / RAMB16 / DSP48 / Fmax of x16.syr
# rtl/sv2v/ comes from tools/sv2v.sh (run it after a change of the SystemVerilog sources);
# karabas_<board>.prj from tools/mkprj.sh.
ISE_SETTINGS ?= /opt/Xilinx/14.7/ISE_DS/settings64.sh
XIL = source $(ISE_SETTINGS) > /dev/null; nice -n 19
SHELL = /bin/bash
.SHELLFLAGS = -e -o pipefail -c

prj_src = $(shell sed -n 's/^[a-z]* [a-z0-9_]* "\(.*\)"/\1/p' $(1) 2>/dev/null)

.NOTPARALLEL:

PART = xc6slx25-ftg256-2
BOARDS = minig mini go
KG = x16.kg
JSON = core.json

all: $(BOARDS)

# map / par options (cost table 2 by default, the rule of all the cores)
MAP_T_minig ?= 2
MAP_T_mini ?= 2
MAP_T_go ?= 2
MAP = -logic_opt off -ol high -xe n -xt 3 -register_duplication off -r 4 -global_opt off -mt 2 -detail -ir off -pr b -lc auto -power off
PAR = -ol high -xe c -mt 4
INCLUDES = $(wildcard ../modules/rtl/mcu/*.vh)

define board
SRC_$(1) := $$(call prj_src,karabas_$(1).prj)

karabas_$(1).ngc: karabas_$(1).prj karabas_$(1).xst $$(SRC_$(1)) $(INCLUDES) rtl/vera/palette_ram.mem
	mkdir -p xst/projnav.tmp
	$(XIL) xst -intstyle ise -ifn karabas_$(1).xst -ofn karabas_$(1).syr

karabas_$(1).bin: karabas_$(1).ngc karabas_$(1).ucf karabas_$(1).ut
	$(XIL) ngdbuild -intstyle ise -dd _ngo -nt timestamp -uc karabas_$(1).ucf -p $(PART) karabas_$(1).ngc karabas_$(1).ngd
	$(XIL) map -intstyle ise -p $(PART) -w $(MAP) -t $(MAP_T_$(1)) -o karabas_$(1)_map.ncd karabas_$(1).ngd karabas_$(1).pcf
	$(XIL) par -w -intstyle ise $(PAR) karabas_$(1)_map.ncd karabas_$(1).ncd karabas_$(1).pcf
	$(XIL) trce -intstyle ise -v 3 -s 2 -n 3 -fastpaths -xml karabas_$(1).twx karabas_$(1).ncd -o karabas_$(1).twr karabas_$(1).pcf -ucf karabas_$(1).ucf
	$(XIL) bitgen -intstyle ise -f karabas_$(1).ut karabas_$(1).ncd

kg_$(1).stamp: karabas_$(1).bin $(JSON)
	python3 tools/check_osd.py $(JSON)
	python3 make_core.py $(JSON) $(KG) --boards $(1)
	touch $$@

$(1): kg_$(1).stamp
$(1)-xst: karabas_$(1).ngc
$(1)-impl: karabas_$(1).bin
$(1)-core: kg_$(1).stamp
$(1)-report:
	@grep -E "Number of (Slice LUTs|occupied Slices|RAMB16BWERs|RAMB8BWERs|DSP48A1s):" karabas_$(1)_map.mrp
	@grep -E "constraints? (was|were) met|constraints? not met|Timing Score" karabas_$(1).par | sort -u
endef

$(foreach b,$(BOARDS),$(eval $(call board,$(b))))

x16.ngc: x16.prj x16.xst $(call prj_src,x16.prj) rtl/vera/palette_ram.mem
	mkdir -p xst/projnav.tmp
	$(XIL) xst -intstyle ise -ifn x16.xst -ofn x16.syr

x16-xst: x16.ngc

x16-report:
	@sed -n '/Device utilization summary/,/Partition Resource Summary/p' x16.syr | grep -E "Number of (Slice Registers|Slice LUTs|Block RAM/FIFO|DSP48)"
	@grep -E "Minimum period|Maximum output required|Minimum input arrival" x16.syr | sort -u | head -6

.PHONY: all x16-xst x16-report $(BOARDS) $(BOARDS:=-xst) $(BOARDS:=-impl) $(BOARDS:=-core) $(BOARDS:=-report)
