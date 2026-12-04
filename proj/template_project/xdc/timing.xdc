# =============================================================================
#  timing.xdc -- clocks and timing exceptions
#
#  The PS clock (FCLK_CLK0) is constrained automatically by the Zynq PS7 IP,
#  so no create_clock is needed here. Only add clocks that enter through pins.
#  [EDIT] add a comment for every exception: what it is and why it is safe.
# =============================================================================

# LEDs are slow human-visible outputs; no timing relationship to any clock matters.
set_false_path -to [get_ports {led[*]}]
