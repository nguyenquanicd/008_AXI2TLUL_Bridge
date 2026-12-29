# axi2tlul_bridge.sdc - timing constraints of m_vlsit_axi2tlul_top (specification section 17.1)
# Single clock, fully synchronous, no timing exception (EXC-001 is "none").
# Clock target: 800 MHz (T_MAIN = 1.25 ns). TBD-001 is waived: the I/O delay fractions are goals of this IP.
# The fractions below are the goals of section 17.1.2; the SoC integrator owns the real I/O delays.
#
#   set T_MAIN 1.25
#   source axi2tlul_bridge.sdc

if {![info exists T_MAIN]} {
  error "axi2tlul_bridge.sdc: set T_MAIN (clock period in ns, 1.25 for the 800 MHz target) before sourcing this file"
}

# Clock (CLK-MAIN): primary clock, 50 % duty cycle.
create_clock -name CLK_MAIN -period $T_MAIN -waveform [list 0.0 [expr {$T_MAIN * 0.5}]] [get_ports i_clk_main]

# Inputs. Every split below is the table of section 17.1.2: external delay + IP budget = one period.
# Request and response payload with its valid: 55 % external, 45 % inside the IP. The AXI request inputs go straight
# into the input slices (DEC-028); the TL-UL response inputs reach flip-flops through the tag decode.
set_input_delay -clock CLK_MAIN -max [expr {$T_MAIN * 0.55}] [get_ports {i_axi_ar* i_axi_aw* i_axi_w* i_tl_d_*}]

# Ready inputs, which fan out to register enables and pointers: 65 % external, 35 % inside the IP.
set_input_delay -clock CLK_MAIN -max [expr {$T_MAIN * 0.65}] [get_ports {i_axi_rready i_axi_bready i_tl_a_ready}]

# All inputs, hold side.
set_input_delay -clock CLK_MAIN -min 0.0                     [get_ports {i_axi_* i_tl_*}]

# Outputs: every output is a flip-flop output (REQ-IF-002), so the IP budget is the clock-to-output delay.
set_output_delay -clock CLK_MAIN -max [expr {$T_MAIN * 0.40}] [get_ports {o_axi_* o_tl_* o_evt_*}]
set_output_delay -clock CLK_MAIN -min 0.0                     [get_ports {o_axi_* o_tl_* o_evt_*}]

# Reset: asserted asynchronously and released synchronously by the SoC reset controller (RST-MAIN). Recovery
# and removal checks of the flip-flops are timed against CLK_MAIN; the reset input has no input delay here
# because its timing is owned by the reset controller of the SoC.
