# =============================================================================
#  src.tcl  --  description of THIS project, read by scripts/build.tcl
# =============================================================================
#
#  RULES
#    * Only `set` statements. No commands, no [brackets], no procs.
#    * Paths are relative to THIS folder (use ../../common/... for shared code).
#    * List every file explicitly. No wildcards. Forward slashes only.
#    * No comments inside the { } lists (put them above the list).
#    * The project name is the folder name. It does not appear in this file.
#
#  WHAT TO CHANGE FOR A NEW PROJECT
#    [EDIT]  you will change this
#    [KEEP]  leave alone unless you have a reason
#    [STUB]  optional feature that build.tcl does NOT support yet; leave it empty/commented
#
#  Typical edits: add/remove files in `rtl` and `xdc` (marked [EDIT]). That is usually all.
# =============================================================================


# ---- Format version ---------------------------------------------------------
# [KEEP] must match SPEC_VERSION in scripts/build.tcl
set spec_version 1


# ---- Target hardware --------------------------------------------------------
# [KEEP] PYNQ-Z2. board_part must exist in the repo's boards/ folder.
set part       xc7z020clg400-1
set board_part tul.com.tw:pynq-z2:part0:1.0


# ---- Block design -----------------------------------------------------------
# [KEEP] Exported Tcl for the block design (always named "system"). The build
# recreates the design from this file. It is overwritten by the `export` stage,
# never edited by hand. Delete this line for a project with no block design,
# and then set `top` below.
set bd_tcl bd/system_bd.tcl

# [KEEP] Top module. Default is system_wrapper (block design present).
# Uncomment only for a project with no block design.
# set top my_top_module


# ---- RTL (Verilog) ----------------------------------------------------------
# [EDIT] every Verilog file the design needs, in any order.
# Shared modules live in the repo's common/rtl/ folder.
set rtl {
    rtl/regs.v
    rtl/top.v
}


# ---- Constraints ------------------------------------------------------------
# [EDIT] every .xdc file: pins/IO standards, and clocks/timing exceptions.
set xdc {
    xdc/pins.xdc
    xdc/timing.xdc
}


# ---- Optional features ------------------------------------------------------
# Everything below is a [STUB]: build.tcl rejects non-empty values until the
# feature is implemented. Shown here so you can see where they will go.

# [STUB] IP configuration files, one folder per IP.
# set ip_xci {
#     ip/my_fifo/my_fifo.xci
# }

# [STUB] Verilog parameters overriding the top module's defaults.
# set generics {
#     LED_SHIFT=22
# }

# [STUB] Checks that must pass for the build to succeed (e.g. timing_met no_unconstrained).
# set gates {timing_met no_unconstrained}

# [STUB] Project-specific checks run after implementation.
# set verify_tcl verify.tcl

# Simulation sources: checked for existence, but used by the simulation flow, not by build.tcl.
# set sim_sv  { sim/tb_regs.sv }
# set sim_top tb_regs
