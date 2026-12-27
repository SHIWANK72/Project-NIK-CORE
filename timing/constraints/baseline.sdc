
# ==========================================
# NIK-CORE V1
# Ideal Clock Pre-Layout Timing Baseline
# SKY130A | 100 MHz
# ==========================================

# Main clock
create_clock -name core_clk \
-period 10.000 \
-waveform {0.000 5.000} \
[get_ports clk]

# Ideal setup uncertainty
set_clock_uncertainty -setup 0.000 \
[get_clocks core_clk]

# Ideal hold uncertainty
set_clock_uncertainty -hold 0.000 \
[get_clocks core_clk]

# No additional external output capacitance
set_load 0.000 [all_outputs]
