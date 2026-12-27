# Modified for NIK-CORE V1 by Shiwank Gupta, 2026.
# Added clock buffer cloning and connectivity verification.
# Copyright 2020-2022 Efabless Corporation
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
source $::env(SCRIPTS_DIR)/openroad/common/io.tcl
set read_args [list]
if { $::env(CTS_MULTICORNER_LIB) } {
    lappend read_args -lib_fastest $::env(LIB_CTS_FASTEST)
    lappend read_args -lib_slowest $::env(LIB_CTS_SLOWEST)
}
lappend read_args -lib_typical $::env(LIB_CTS)
read {*}$read_args

# set rc values
source $::env(SCRIPTS_DIR)/openroad/common/set_rc.tcl
estimate_parasitics -placement

# Clone clock tree inverters next to register loads
# so cts does not try to buffer the inverted clocks.
repair_clock_inverters

puts "\[INFO\]: Configuring cts characterization..."
set cts_characterization_args [list]
lappend -max_cap [expr {$::env(CTS_MAX_CAP) * 1e-12}]; # pF -> F
if { [info exists ::env(MAX_TRANSITION_CONSTRAINT)] } {
    lappend -max_slew [expr {$::env(MAX_TRANSITION_CONSTRAINT) * 1e-9}]; # ns -> S
}
configure_cts_characterization {*}$cts_characterization_args

puts "\[INFO]: Performing clock tree synthesis..."
puts "\[INFO]: Looking for the following net(s): $::env(CLOCK_NET)"
puts "\[INFO]: Running Clock Tree Synthesis..."

set arg_list [list]

lappend arg_list -buf_list $::env(CTS_CLK_BUFFER_LIST)
lappend arg_list -root_buf $::env(CTS_ROOT_BUFFER)
lappend arg_list -sink_clustering_size $::env(CTS_SINK_CLUSTERING_SIZE)
lappend arg_list -sink_clustering_max_diameter $::env(CTS_SINK_CLUSTERING_MAX_DIAMETER)
lappend arg_list -sink_clustering_enable

if { $::env(CTS_DISTANCE_BETWEEN_BUFFERS) != 0 } {
    lappend arg_list -distance_between_buffers $::env(CTS_DISTANCE_BETWEEN_BUFFERS)
}

if { $::env(CTS_DISABLE_POST_PROCESSING) } {
    lappend arg_list -post_cts_disable
}

clock_tree_synthesis {*}$arg_list

set_propagated_clock [all_clocks]

estimate_parasitics -placement
puts "\[INFO]: Repairing long wires on clock nets..."
# CTS leaves a long wire from the pad to the clock tree root.
repair_clock_nets -max_wire_length $::env(CTS_CLK_MAX_WIRE_LENGTH)

estimate_parasitics -placement
write

puts "\[INFO\]: Legalizing..."
source $::env(SCRIPTS_DIR)/openroad/common/dpl_cell_pad.tcl

detailed_placement

if { [info exists ::env(PL_OPTIMIZE_MIRRORING)] && $::env(PL_OPTIMIZE_MIRRORING) } {
    optimize_mirroring
}

puts "NIK_CORE_ECO_START"
set block [ord::get_db_block]

puts "========== NIK-CORE CLOCK ECO =========="

proc require_object {obj label} {
    if {$obj eq "NULL" || $obj eq ""} {
        error "Missing object: $label"
    }
    return $obj
}

proc get_terminal {inst name} {
    foreach term [$inst getITerms] {
        if {[[$term getMTerm] getName] eq $name} {
            return $term
        }
    }
    error "Missing terminal: $name"
}

proc clone_branch {block original clone netname sinks x y} {

    set old [require_object \
        [$block findInst $original] $original]

    set original_master [$old getMaster]

    set db [ord::get_db]

    set master NULL

    foreach lib [$db getLibs] {

        set candidate [$lib findMaster sky130_fd_sc_hd__clkbuf_8]

        if {$candidate ne "NULL" && $candidate ne ""} {
            set master $candidate
            break
        }
    }

    require_object $master "CLKBUF8 master"

    puts "Original master: [$original_master getName]"
    puts "Selected clone master: [$master getName]"

    if {[$master getName] ne "sky130_fd_sc_hd__clkbuf_8"} {
        error "Incorrect clone master"
    }

    set oldout [get_terminal $old X]
    set oldnet [$oldout getNet]

    puts "Original buffer: $original"
    puts "Original net: [$oldnet getName]"
    puts "Clone: $clone"

    if {[$block findInst $clone] ne "NULL" &&
        [$block findInst $clone] ne ""} {
        error "Clone already exists"
    }

    if {[$block findNet $netname] ne "NULL" &&
        [$block findNet $netname] ne ""} {
        error "ECO net already exists"
    }

    set newinst [require_object \
        [odb::dbInst_create $block $master $clone] $clone]

    set newnet [require_object \
        [odb::dbNet_create $block $netname] $netname]

    $newnet setSigType CLOCK

    $newinst setOrient R0
    $newinst setLocation $x $y
    $newinst setPlacementStatus PLACED

    foreach pin {A VPWR VGND VPB VNB} {

        set oldpin [get_terminal $old $pin]
        set newpin [get_terminal $newinst $pin]

        set source [require_object \
            [$oldpin getNet] $pin]

        $newpin connect $source

        puts "Connected $clone/$pin to [$source getName]"
    }

    set output [get_terminal $newinst X]

    $output connect $newnet

    foreach name $sinks {

        set ff [require_object \
            [$block findInst $name] $name]

        set clkpin [get_terminal $ff CLK]

        set current [require_object \
            [$clkpin getNet] "$name/CLK"]

        if {[$current getName] ne [$oldnet getName]} {
            error "Unexpected clock connection: $name"
        }

        $clkpin disconnect
        $clkpin connect $newnet

        puts "Moved $name/CLK to $netname"
    }
}

puts "========== CLONING BRANCH A =========="

clone_branch $block \
    clkbuf_1_0__f_clk \
    eco_clkbuf_A \
    eco_clknet_A \
    {_191_ _199_ _201_ _204_ _205_ _209_} \
    28520 27200

puts "========== CLONING BRANCH B =========="

clone_branch $block \
    clkbuf_1_1__f_clk \
    eco_clkbuf_B \
    eco_clknet_B \
    {_192_ _193_ _194_ _195_ _196_ _198_} \
    38180 44880

puts "========== CONNECTIVITY VERIFICATION =========="

foreach {name expected} {
    clknet_0_clk 4
    clknet_1_0__leaf_clk 6
    clknet_1_1__leaf_clk 6
    eco_clknet_A 6
    eco_clknet_B 6
} {

    set net [require_object [$block findNet $name] $name]

    set loads 0
    set drivers 0

    foreach pin [$net getITerms] {

        set dir [[$pin getMTerm] getIoType]

        if {$dir eq "INPUT"} {
            incr loads
        }

        if {$dir eq "OUTPUT"} {
            incr drivers
        }
    }

    puts "$name Drivers=$drivers Loads=$loads"

    if {$drivers != 1 || $loads != $expected} {
        error "Connectivity verification failed: $name"
    }
}

set instances [llength [$block getInsts]]
set nets [llength [$block getNets]]

puts "Instances: $instances"
puts "Nets: $nets"

if {$instances != 206 || $nets != 144} {
    error "Unexpected database size"
}


puts "NIK_CORE_ECO_CONNECTIVITY_OK"

detailed_placement

puts "NIK_CORE_ECO_LEGALIZED"
estimate_parasitics -placement

write
if { [catch {check_placement -verbose} errmsg] } {
    puts stderr $errmsg
    exit 1
}

puts "cts_report"
report_cts
puts "cts_report_end"
