
puts "========================================"
puts " NIK-CORE V1 VECTORLESS POWER ANALYSIS"
puts "========================================"

set corner $::env(STA_CORNER)

set liberty $::env(STA_LIB)

set activity $::env(SWITCH_ACTIVITY)

puts "Corner: $corner"
puts "Global activity: $activity"
puts "Duty probability: 0.50"
puts "Frequency: 100 MHz"

read_liberty $liberty

read_verilog synthesis/netlist/nik-core-sky130.v

link_design processor_top

source timing/constraints/constrained.sdc

puts "========== DESIGN INFORMATION =========="

puts "Registers: [llength [all_registers -cells]]"

report_units

puts "========== ACTIVITY SETTING =========="

set_power_activity -global \
-activity $activity \
-duty 0.50

puts "========== POWER REPORT =========="

report_power -digits 8

puts "========== POWER ANALYSIS COMPLETED =========="

exit
