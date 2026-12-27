# NIK-CORE V1
# OpenLane-derived pre-layout interface experiment
# Reference frequency 100 MHz

create_clock -name core_clk \
-period 10.000 \
-waveform {0.000 5.000} \
[get_ports clk]

# Clock characteristics

set_clock_transition 0.150 \
[get_clocks core_clk]

set_clock_uncertainty 0.250 \
[get_clocks core_clk]

# External timing assumptions
# Reproduce the original OpenLane I/O budget

set_input_delay 2.000 \
-clock [get_clocks core_clk] \
[get_ports rst]

set_output_delay 2.000 \
-clock [get_clocks core_clk] \
[all_outputs]

# External output load in pF

set_load -pin_load 0.0334 [all_outputs]

# Input driver models

set_driving_cell \
-lib_cell sky130_fd_sc_hd__inv_2 \
-pin Y \
[get_ports clk]

set_driving_cell \
-lib_cell sky130_fd_sc_hd__inv_2 \
-pin Y \
[get_ports rst]

# Timing derates

set_timing_derate -early 0.950

set_timing_derate -late 1.050

# Electrical design constraints

set_max_transition 0.750 [current_design]

set_max_fanout 10 [current_design]
