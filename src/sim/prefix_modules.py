#!/usr/bin/env python3
# Prefixes every module defined in a ghdl --synth Verilog file (and its instances there), except the
# top: the 65C02 and the 65C816 both have an entity "alu".
import re, sys
path, prefix, keep = sys.argv[1], sys.argv[2], sys.argv[3]
s = open(path).read()
names = set(re.findall(r'^module\s+(\\?\S+)', s, re.M)) - {keep}
for n in sorted(names, key=len, reverse=True):
    s = re.sub(r'(^module\s+)' + re.escape(n) + r'\b', r'\g<1>' + prefix + n, s, flags=re.M)
    s = re.sub(r'(^\s*)' + re.escape(n) + r'(\s+\S+\s*\()', r'\g<1>' + prefix + n + r'\2', s, flags=re.M)
open(path, 'w').write(s)
