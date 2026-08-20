# ==========================================================
# APB GPIO QuestaSim Makefile
# ==========================================================

VSIM = vsim
VLOG = vlog
VLIB = vlib

TOP = tb_apb_gpio
WORK = sim/work

# PULP APB GPIO RTL
RTL_SRCS = rtl/apb_gpio/rtl/apb_gpio.sv

# Testbench
TB_SRCS = tb/tb_apb_gpio.sv


# ==========================================================
# Default target
# ==========================================================

all: run


# ==========================================================
# Compile
# ==========================================================

compile:
	@if not exist sim mkdir sim
	$(VLIB) $(WORK)
	$(VLOG) -sv -work $(WORK) $(RTL_SRCS) $(TB_SRCS)


# ==========================================================
# Run simulation
# ==========================================================

run: compile
	$(VSIM) -c -lib $(WORK) $(TOP) -do "run -all; quit -f"


# ==========================================================
# GUI simulation
# ==========================================================

gui: compile
	$(VSIM) -gui -lib $(WORK) $(TOP) -do "do sim/run.do"


# ==========================================================
# Clean generated files
# ==========================================================

clean:
	rmdir /S /Q $(WORK)