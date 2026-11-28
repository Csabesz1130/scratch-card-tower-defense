LOVE ?= love
LUA ?= lua
PYTHON ?= python
RUNS ?= 1000
SEED ?= 1

.PHONY: run test sim sfx localize check clean

run:
	$(LOVE) .

test:
	$(LUA) sim/test_core.lua

sim:
	$(LUA) sim/headless_sim.lua $(RUNS) $(SEED)

sfx:
	$(PYTHON) tools/synth_sfx.py

localize:
	$(PYTHON) tools/localize.py $(LANG)

check:
	$(MAKE) test

clean:
	rm -rf makelove-build build dist balance_report.csv
