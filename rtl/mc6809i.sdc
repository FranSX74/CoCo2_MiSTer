# mc6809i loads its registers only when E or Q falls. Two such edges are at
# least 8 clk_sys cycles apart, so paths between CPU registers get 4 cycles.
set cpu_regs [get_registers -nowarn {*|mc6809i:cpu|*}]
if {[get_collection_size $cpu_regs] > 0} {
    set_multicycle_path -from $cpu_regs -to $cpu_regs -setup -end 4
    set_multicycle_path -from $cpu_regs -to $cpu_regs -hold -end 3
}

# The CPU type changes only together with a reset of the machine.
set cpu_type [get_registers -nowarn {*|cpu6309}]
if {[get_collection_size $cpu_type] > 0 && [get_collection_size $cpu_regs] > 0} {
    set_multicycle_path -from $cpu_type -to $cpu_regs -setup -end 4
    set_multicycle_path -from $cpu_type -to $cpu_regs -hold -end 3
}
