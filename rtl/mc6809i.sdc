# mc6809i loads its registers only when E or Q falls. Two such edges are at
# least 8 clk_sys cycles apart. DOut and RnW come from combinational logic,
# but the devices use them only near the end of the E cycle. So paths from
# the CPU registers get 4 clk_sys cycles.
set cpu_regs [get_registers -nowarn {*|mc6809i:cpu|*}]
set clk_sys_regs [get_registers -nowarn {emu:emu|*}]
if {[get_collection_size $cpu_regs] > 0} {
    set_multicycle_path -from $cpu_regs -to $clk_sys_regs -setup -end 4
    set_multicycle_path -from $cpu_regs -to $clk_sys_regs -hold -end 3
}

# The OSD machine options change only together with a reset of the machine.
# The SuperSprite VDP lock changes only when its PLL starts.
set osd_regs [get_registers -nowarn {*|cpu6309 *|mpi_enabled *|ssfm_enabled *|disk_cart_enabled *|dragon64 *|dragon *|vdp_lock_sync[1]}]
if {[get_collection_size $osd_regs] > 0} {
    set_multicycle_path -from $osd_regs -to $clk_sys_regs -setup -end 4
    set_multicycle_path -from $osd_regs -to $clk_sys_regs -hold -end 3
}

# The CPU writes the Multi-Pak slot register in a write cycle. The new
# value selects the data for later read cycles only.
set mpi_regs [get_registers -nowarn {*|mpi:*|* *|ssfm_audio:*|psg_address[*] *|ssfm_audio:*|psg_selected}]
if {[get_collection_size $mpi_regs] > 0 && [get_collection_size $cpu_regs] > 0} {
    set_multicycle_path -from $mpi_regs -to $cpu_regs -setup -end 4
    set_multicycle_path -from $mpi_regs -to $cpu_regs -hold -end 3
}

# The iMMUnity registers change in a write cycle to the board's own
# registers. The new mapping applies from the next CPU cycle.
set mmu_regs [get_registers -nowarn {*|immunity:*|init0[*] *|immunity:*|init1[*] *|immunity:*|dat* *|immunity_enabled *|ide_enabled}]
if {[get_collection_size $mmu_regs] > 0} {
    set_multicycle_path -from $mmu_regs -to $clk_sys_regs -setup -end 4
    set_multicycle_path -from $mmu_regs -to $clk_sys_regs -hold -end 3
}

# Peripheral read registers load early in the CPU cycle, a few clocks
# after the access starts, and hold until E falls. The CPU takes the data
# only when E falls.
set read_regs [get_registers -nowarn {*|ssfm_vdp:*|cpu_response[*] *|sdram_arbiter:*|a_rdata[*] *|jt49:*|dout[*] *|ide:*|read_data[*]}]
if {[get_collection_size $read_regs] > 0 && [get_collection_size $cpu_regs] > 0} {
    set_multicycle_path -from $read_regs -to $cpu_regs -setup -end 4
    set_multicycle_path -from $read_regs -to $cpu_regs -hold -end 3
}
