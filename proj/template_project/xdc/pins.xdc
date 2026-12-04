# =============================================================================
#  pins.xdc -- physical pin assignments (PYNQ-Z2)
#  [EDIT] add a block per new external port. Port names must match the block
#  design's external ports exactly (here: "led").
#  Pins below are from the TUL PYNQ-Z2 master XDC.
# =============================================================================

# LEDs LD0..LD3 (3.3 V)
set_property -dict {PACKAGE_PIN R14 IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN P14 IOSTANDARD LVCMOS33} [get_ports {led[1]}]
set_property -dict {PACKAGE_PIN N16 IOSTANDARD LVCMOS33} [get_ports {led[2]}]
set_property -dict {PACKAGE_PIN M14 IOSTANDARD LVCMOS33} [get_ports {led[3]}]
