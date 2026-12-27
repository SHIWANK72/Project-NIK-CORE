puts "========================================"
puts " NIK-CORE V1 PRE-LAYOUT STA"
puts "========================================"

set corner $::env(STA_CORNER)
set liberty $::env(STA_LIB)

puts "Corner: $corner"
puts "Library: $liberty"

# Read timing library

read_liberty $liberty

# Read mapped netlist

read_verilog build/synthesis/nik-core-sky130.v

# Link top-level design

link_design processor_top

# Load timing constraints

source $::env(STA_SDC)

# Register information

puts "========== REGISTER COUNT =========="

puts "Registers: [llength [all_registers -cells]]"

# Constraint validation

puts "========== CONSTRAINT CHECK =========="

check_setup -verbose

# Maximum delay analysis

puts "========== SETUP ANALYSIS =========="

report_checks \
-from [all_registers -clock_pins] \
-to [all_registers -data_pins] \
-path_delay max \
-group_count 5 \
-endpoint_count 1 \
-format full_clock \
-fields {capacitance slew input_pin net} \
-digits 5

# Minimum delay analysis

puts "========== HOLD ANALYSIS =========="

report_checks \
-from [all_registers -clock_pins] \
-to [all_registers -data_pins] \
-path_delay min \
-group_count 5 \
-endpoint_count 1 \
-format full_clock \
-fields {capacitance slew input_pin net} \
-digits 5

# Overall timing summary

puts "========== WORST SLACK =========="

report_worst_slack -digits 5

puts "========== TOTAL NEGATIVE SLACK =========="

report_tns -digits 5

if {$::env(STA_SDC) eq "timing/constraints/interface.sdc"} {
    source timing/scripts/interface-checks.tcl
}

puts "========== STA COMPLETED =========="

exit
