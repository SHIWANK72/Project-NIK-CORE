
# ==========================================
# NIK-CORE V1
# Experiment B - Constrained Pre-Layout STA
# ==========================================

# 100 MHz clock

create_clock -name core_clk \
-period 10.000 \
-waveform {0.000 5.000} \
[get_ports clk]

# Setup uncertainty: 100 ps

set_clock_uncertainty -setup 0.100 \
[get_clocks core_clk]

# Hold uncertainty: 50 ps

set_clock_uncertainty -hold 0.050 \
[get_clocks core_clk]

# Clock transition: 100 ps

set_clock_transition 0.100 \
[get_clocks core_clk]

# External capacitive load: 10 fF

set_load 0.010 [all_outputs]
