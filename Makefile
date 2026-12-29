# 008_AXI2TLUL_Bridge - RTL lint, rule check and regression.
# Run with GNU make (MSYS2/Git Bash on Windows). OSS CAD Suite is used for Verilator/slang/iverilog.
# Set PY, SKILL or OSSCAD in the environment or on the command line when the defaults do not fit:
#   PY      Python 3.8 or later
#   SKILL   folder with vlsit_lint_rtl.py and vlsit_rtl_check.py (needed by lint and rule only)
#   OSSCAD  OSS CAD Suite folder; empty when its tools are already on PATH
PY       ?= python
SKILL    ?= $(HOME)/.claude/skills/vlsit-rtl-generator/scripts
OSSCAD   ?= C:/Tools/oss-cad-suite

# Put OSS CAD Suite bin/ and lib/ on PATH so iverilog/vvp find their DLLs.
ifneq ($(strip $(OSSCAD)),)
  ifneq ($(wildcard $(OSSCAD)/bin),)
    OSSCAD_P := $(or $(shell cygpath -u "$(OSSCAD)" 2>/dev/null),$(OSSCAD))
    PATHSEP  := $(if $(findstring ;,$(PATH)),;,:)
    export PATH := $(OSSCAD_P)/bin$(PATHSEP)$(OSSCAD_P)/lib$(PATHSEP)$(PATH)
  endif
endif

IVERILOG ?= iverilog
VVP      ?= vvp

FLIST    := rtl/filelist.f
TOP      := m_vlsit_axi2tlul_top
TB_TOP   := tb_axi2tlul
TB_SRCS  := ../verification/env/tb_axi2tlul.sv ../verification/tests/axi2tlul_checks.sv
RUN_DIR  := verification/sim/make_verify
RUNNER   := verification/tests/vlsit_run_sim.py

.PHONY: help lint rule verify params regress scenarios mutants

help:
	@echo "make lint    - Verilator lint of $(FLIST)"
	@echo "make rule    - VLSIT RTL rule check (v2)"
	@echo "make verify  - compile + run the testbench, base configuration (iverilog)"
	@echo "make regress - regression of 11 configurations x 3 seeds (runner)"
	@echo "make params  - illegal parameter values have to stop the build (runner)"
	@echo "make scenarios - 19 waveforms against the specification figures (runner)"
	@echo "make mutants - 33 injected bugs that the testbench has to find (runner)"

lint:
	$(PY) $(SKILL)/vlsit_lint_rtl.py lint $(FLIST) --top $(TOP) --tool verilator

rule:
	$(PY) $(SKILL)/vlsit_rtl_check.py check rtl

verify:
	@mkdir -p $(RUN_DIR)
	cd rtl && $(IVERILOG) -g2012 -DVLSIT_SYNTHESIS -s $(TB_TOP) -o ../$(RUN_DIR)/sim.vvp -f filelist.f $(TB_SRCS)
	$(VVP) $(RUN_DIR)/sim.vvp | tee $(RUN_DIR)/verify.log | tail -5

regress:
	$(PY) $(RUNNER) regress --seeds 1,2,3

params scenarios mutants:
	$(PY) $(RUNNER) $@
