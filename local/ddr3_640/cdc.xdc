# Implementation-only. Camera PCLK uses the established non-clock Pmod pin.
set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets ov_pclk_IBUF]

# Toggle synchronizers: only the first receiving stage is asynchronous.
# First-to-second-stage paths remain normally timed for metastability settling.
set_false_path -to [get_pins engine/req_meta_reg/D]
set_false_path -to [get_pins display/ack_meta_reg/D]
set_false_path -to [get_pins display/vid_meta_reg/D]
set_false_path -to [get_pins -hier -filter {NAME =~ status_meta_reg*/D}]

# Asynchronous assertion / synchronous release reset chains. Recovery/removal
# at these first two synchronizer flops is intentionally asynchronous; resets
# of the downstream functional registers remain timed in their own domains.
set_false_path -to [get_pins {view_meta_reg/CLR view_reset_n_reg/CLR cam_meta_reg/CLR cam_reset_n_reg/CLR ui_meta_reg/CLR ui_reset_n_reg/CLR}]

# Bundled-data mailboxes. Request y/epoch are held until acknowledgement.
# Destination detects the toggle no earlier than two full UI periods after
# launch (24.615 ns). Bound the entire data path to 20 ns, including the
# line-offset calculation, rather than timing it against a coincidental
# 3.077 ns phase relationship between independent clocking circuits.
set_max_delay -datapath_only 20.000 -from [get_cells -hier -filter {NAME =~ display/req_y_reg* || NAME == display/req_epoch_reg}] -to [get_clocks clk_pll_i]

# Returned y/epoch/good stay stable until the next completed line. The VGA
# consumer observes the ack after at least two full 40 ns periods (80 ns).
set_max_delay -datapath_only 60.000 -from [get_cells -hier -filter {NAME =~ engine/ack_y_reg* || NAME == engine/ack_epoch_reg || NAME == engine/ack_good_reg}] -to [get_clocks c25]
