# The SuperSprite FM+ V9958 runs on its own clock. Only the first stage of
# a toggle, interrupt, lock or reset synchronizer sees an asynchronous input.
set ssfm_sync_first [get_registers -nowarn {
    *|*dragoncoco*|vdp_lock_sync[0]
    *|*ssfm_vdp*|ack_sync[0]
    *|*ssfm_vdp*|nmi_sync[0]
    *|*ssfm_vdp*|request_sync[0]
    *|*ssfm_vdp*|pixel_sync[0]
    *|*ssfm_vdp*|reset_vdp[*]
}]
if {[get_collection_size $ssfm_sync_first] > 0} {
    set_false_path -to $ssfm_sync_first
}

# Payloads stay stable across their two-stage toggle synchronizers.
# Keep their path delays shorter than the synchronizer latency.
foreach {src dst delay} {
    {*|*ssfm_vdp*|cpu_*_latched*} {*|*ssfm_vdp*|vdp_port* *|*ssfm_vdp*|vdp_write* *|*ssfm_vdp*|vdp_data*} 40
    {*|*ssfm_vdp*|vdp_response*}  {*|*ssfm_vdp*|cpu_response*} 25
    {*|*ssfm_vdp*|vdp_pixel[*]}  {*|*ssfm_vdp*|video[*]} 25
} {
    set from_regs [get_registers -nowarn $src]
    set to_regs [get_registers -nowarn $dst]
    if {[get_collection_size $from_regs] > 0 && [get_collection_size $to_regs] > 0} {
        set_max_delay -from $from_regs -to $to_regs $delay
        set_min_delay -from $from_regs -to $to_regs 0
    }
}
