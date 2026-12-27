
puts "========== OUTPUT SETUP PATHS =========="

report_checks \
-from [all_registers -clock_pins] \
-to [all_outputs] \
-path_delay max \
-group_count 20 \
-endpoint_count 1 \
-format full_clock \
-digits 5

puts "========== OUTPUT HOLD PATHS =========="

report_checks \
-from [all_registers -clock_pins] \
-to [all_outputs] \
-path_delay min \
-group_count 20 \
-endpoint_count 1 \
-format full_clock \
-digits 5

puts "========== RESET RECOVERY =========="

report_checks \
-from [get_ports rst] \
-to [all_registers -async_pins] \
-path_delay max \
-group_count 30 \
-endpoint_count 1 \
-format full_clock \
-digits 5

puts "========== RESET REMOVAL =========="

report_checks \
-from [get_ports rst] \
-to [all_registers -async_pins] \
-path_delay min \
-group_count 30 \
-endpoint_count 1 \
-format full_clock \
-digits 5

puts "========== ELECTRICAL VIOLATIONS =========="

report_check_types \
-max_slew \
-max_capacitance \
-max_fanout \
-violators \
-digits 5

puts "========== INTERFACE CHECKS COMPLETED =========="
