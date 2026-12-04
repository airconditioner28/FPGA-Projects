# =============================================================================
#  build.tcl  --  shared build script for every project under proj/
# =============================================================================
#
#  USAGE (run from the repo root; paths are relative to the repo root)
#
#    vivado -mode batch -source scripts/build.tcl -tclargs proj/<name> <stage> [--force]
#
#  STAGES
#    check    validate src.tcl, listed files and tools. Creates nothing.
#    create   make an editable project in  build/<name>/gui/   (open the .xpr in the GUI)
#             refuses to overwrite an existing one unless --force
#    export   write the saved block design back to the source tree
#             (the ONLY stage that writes into proj/). Save the BD in the GUI first.
#    all      clean build in build/<name>/release/ : sources -> .bit + .hwh
#
#  OUTPUT of `all`:  build/<name>/release/out/<name>.bit
#                    build/<name>/release/out/<name>.hwh   (same base name: PYNQ needs this)
#                    build/<name>/release/out/manifest.txt
#
#  HOW THIS FILE IS ORGANIZED
#    SECTION 1  settings you may need to EDIT          <-- the only part most people touch
#    SECTION 2  helpers + src.tcl loader/validator     (do not edit casually)
#    SECTION 3  STUBS for future features              (search for [STUB])
#    SECTION 4  project assembly + stages              (do not edit casually)
#    SECTION 5  entry point
#
#  CONVENTIONS
#    [EDIT]  a line a person is expected to change sometimes
#    [STUB]  a placeholder for a feature that is not implemented yet
#
#  Compatibility: Vivado 2024.1 ships Tcl 8.5. Avoid Tcl 8.6-only commands
#  (lmap, try, string cat, lsearch -stride, file tempdir, dict map).
# =============================================================================


# #############################################################################
# ##  SECTION 1 -- SETTINGS  [EDIT]                                          ##
# #############################################################################

# Version of the src.tcl format this script understands. src.tcl must say
# `set spec_version <same number>`. [EDIT] only when the format changes.
set SPEC_VERSION          1

# Vivado version the lab is pinned to. [EDIT] only when the lab upgrades.
# set VIVADO_VERSION        2024.1
set VIVADO_VERSION         2025.2
set STRICT_VIVADO_VERSION 1       ;# 1 = wrong version is an error, 0 = warning

# The block design is ALWAYS called this. The wrapper is then <name>_wrapper.
# Changing this means renaming the design in every project's exported Tcl.
# [EDIT] almost never.
set BD_NAME               system

# Folder names (relative to the repo root, except SRC_FILENAME which lives in each project).
set PROJ_DIR              proj        ;# projects live in proj/<name>/
set BOARD_REPO_DIR        boards      ;# shared board files, one copy for the whole repo
set SRC_FILENAME          src.tcl     ;# the project's description file
set BUILD_DIR             build       ;# generated output, git-ignored

# File types accepted in the `rtl` and `xdc` lists of src.tcl.
set RTL_EXTENSIONS        {.v .vh}    ;# [EDIT] add .sv here when SystemVerilog RTL is allowed
set XDC_EXTENSIONS        {.xdc}

# Parallel jobs for synthesis/implementation. [EDIT] to match the machine.
set JOBS                  4

# --- src.tcl settings this script knows about -------------------------------
# Required in every src.tcl:
set SRC_REQUIRED {spec_version part board_part rtl xdc}
# Optional:
set SRC_OPTIONAL {top bd_tcl ip_xci sim_sv sim_top generics gates verify_tcl}
# Recognized, but NOT IMPLEMENTED yet. A non-empty value is an error rather than
# being silently ignored.  [EDIT] remove a key from this list when its feature
# is implemented in SECTION 3.
set SRC_NOT_YET  {ip_xci generics gates verify_tcl}

# --- stages ------------------------------------------------------------------
set STAGES          {check create export all}
set STAGES_PLANNED  {verify}      ;# [STUB] re-run gates + verify.tcl on a saved checkpoint


# #############################################################################
# ##  SECTION 2 -- HELPERS AND src.tcl LOADER   (do not edit casually)       ##
# #############################################################################

set REPO_ROOT [file normalize [file join [file dirname [file normalize [info script]]] ..]]
set WARN_COUNT 0

proc say  {msg} { puts "\[build\] $msg" }
proc warn {msg} { global WARN_COUNT; incr WARN_COUNT; puts "\[build\] WARNING: $msg" }
proc die  {msg} { puts stderr "\[build\] ERROR: $msg"; exit 1 }

# True when running inside Vivado (not plain tclsh).
proc in_vivado {} { return [expr {[llength [info commands create_project]] > 0}] }

proc usage {} {
    global STAGES
    puts "usage: vivado -mode batch -source scripts/build.tcl -tclargs proj/<name> <stage> \[--force\]"
    puts "stages: $STAGES"
    exit 1
}

proc parse_args {argv} {
    global STAGES STAGES_PLANNED
    set pos {}
    set force 0
    foreach a $argv {
        if {$a eq "--force"} {
            set force 1
        } elseif {$a eq "--strict"} {
            # [STUB] --strict: enforce a minimum gate set (timing met + no unconstrained paths).
            die "--strict is not implemented yet"
        } elseif {[string match -* $a]} {
            die "unknown option '$a'"
        } else {
            lappend pos $a
        }
    }
    if {[llength $pos] != 2} { usage }
    set stage [lindex $pos 1]
    if {[lsearch -exact $STAGES_PLANNED $stage] >= 0} { die "stage '$stage' is planned but not implemented yet" }
    if {[lsearch -exact $STAGES $stage] < 0} { die "unknown stage '$stage' (choose from: $STAGES)" }
    return [list [lindex $pos 0] $stage $force]
}

# Resolve the project folder argument and sanity-check it.
proc resolve_project {arg} {
    global REPO_ROOT PROJ_DIR SRC_FILENAME
    set dir [file normalize [file join $REPO_ROOT $arg]]
    set parent [file normalize [file join $REPO_ROOT $PROJ_DIR]]
    if {[file dirname $dir] ne $parent} { die "project must be a folder directly under $PROJ_DIR/ (got '$arg')" }
    set name [file tail $dir]
    if {![regexp {^[A-Za-z][A-Za-z0-9_]*$} $name]} {
        die "project folder name '$name' must be letters, digits and underscores, starting with a letter"
    }
    if {![file isfile [file join $dir $SRC_FILENAME]]} { die "no $SRC_FILENAME found in $dir" }
    return [list $name $dir]
}

# Evaluate src.tcl in a locked-down interpreter that only allows `set`.
# Returns a dict of {variable value}.
proc read_src {srcfile} {
    set fh [open $srcfile r]
    set text [read $fh]
    close $fh

    set i [interp create -safe]
    set baseline [$i eval {info vars}]
    foreach c [$i eval {info commands}] {
        if {$c ne "set"} { $i hide $c }
    }
    if {[catch {$i eval $text} err]} {
        interp delete $i
        die "src.tcl may contain only 'set' statements: $err"
    }
    set vars {}
    foreach v [interp invokehidden $i info vars] {
        if {[lsearch -exact $baseline $v] >= 0 || $v eq "errorInfo" || $v eq "errorCode"} { continue }
        if {[interp invokehidden $i array exists $v]} {
            interp delete $i
            die "src.tcl: '$v' must be a plain variable, not an array"
        }
        lappend vars $v [$i eval [list set $v]]
    }
    interp delete $i
    return $vars
}

# Validate a list of relative paths from src.tcl. Returns normalized absolute paths.
# `seen` is a dict (array-style, passed by name) of paths already claimed, to catch duplicates.
proc check_paths {key paths exts projdir must_exist seenVar} {
    upvar $seenVar seen
    if {[catch {llength $paths}]} { die "src.tcl: '$key' is not a valid list" }
    # Check the raw text: Tcl list parsing would turn "\t" into a tab and hide the problem.
    if {[string first "\\" $paths] >= 0} { die "src.tcl: '$key' contains a backslash; use forward slashes in paths" }
    set out {}
    foreach p $paths {
        if {[file pathtype $p] ne "relative"}       { die "src.tcl: $key entry '$p' must be a relative path (relative to the project folder)" }
        if {[string first "*" $p] >= 0 || [string first "?" $p] >= 0} {
            die "src.tcl: $key entry '$p' contains a wildcard; list files explicitly"
        }
        set abs [file normalize [file join $projdir $p]]
        if {[llength $exts] > 0 && [lsearch -exact $exts [string tolower [file extension $abs]]] < 0} {
            die "src.tcl: $key entry '$p' has an unexpected extension (allowed: $exts)"
        }
        if {$must_exist && ![file isfile $abs]} { die "src.tcl: $key entry '$p' does not exist ($abs)" }
        if {[info exists seen($abs)]} { die "src.tcl: '$p' is listed more than once (first seen in '$seen($abs)', again in '$key')" }
        set seen($abs) $key
        lappend out $abs
    }
    return $out
}

# All files under dir with one of the given extensions (recursive).
proc find_files {dir exts} {
    set out {}
    if {![file isdirectory $dir]} { return $out }
    foreach f [glob -nocomplain -directory $dir *] {
        if {[file isdirectory $f]} {
            set out [concat $out [find_files $f $exts]]
        } elseif {[lsearch -exact $exts [string tolower [file extension $f]]] >= 0} {
            lappend out [file normalize $f]
        }
    }
    return $out
}

# Load + validate src.tcl. Returns a dict of the validated configuration.
#   stage: some checks differ (export may point at a bd_tcl that does not exist yet).
proc load_config {name projdir stage} {
    global SRC_FILENAME SRC_REQUIRED SRC_OPTIONAL SRC_NOT_YET SPEC_VERSION BD_NAME
    global RTL_EXTENSIONS XDC_EXTENSIONS REPO_ROOT BOARD_REPO_DIR

    set srcfile [file join $projdir $SRC_FILENAME]
    set raw [read_src $srcfile]
    set cfg {}
    foreach {k v} $raw { dict set cfg $k $v }

    # --- keys ---
    set allowed [concat $SRC_REQUIRED $SRC_OPTIONAL]
    foreach k [dict keys $cfg] {
        if {[lsearch -exact $allowed $k] < 0} {
            die "src.tcl: unknown setting '$k' (allowed: $allowed)"
        }
    }
    foreach k $SRC_REQUIRED {
        if {![dict exists $cfg $k]} { die "src.tcl: required setting '$k' is missing" }
    }
    foreach k $SRC_OPTIONAL {
        if {![dict exists $cfg $k]} { dict set cfg $k "" }
    }
    foreach k $SRC_NOT_YET {
        if {[string trim [dict get $cfg $k]] ne ""} {
            die "src.tcl: '$k' is not supported by build.tcl yet (see SECTION 3). Leave it empty for now."
        }
    }

    # --- scalars ---
    if {[dict get $cfg spec_version] ne $SPEC_VERSION} {
        die "src.tcl: spec_version is '[dict get $cfg spec_version]' but build.tcl expects $SPEC_VERSION"
    }
    foreach k {part board_part} {
        set v [dict get $cfg $k]
        if {$v eq "" || [regexp {\s} $v]} { die "src.tcl: '$k' must be a single non-empty word" }
    }

    # --- file lists ---
    array set seen {}
    set must [expr {$stage ne "export"}]
    dict set cfg rtl_abs [check_paths rtl [dict get $cfg rtl] $RTL_EXTENSIONS $projdir 1 seen]
    dict set cfg xdc_abs [check_paths xdc [dict get $cfg xdc] $XDC_EXTENSIONS $projdir 1 seen]
    if {[llength [dict get $cfg rtl_abs]] == 0} { die "src.tcl: 'rtl' is empty" }
    if {[llength [dict get $cfg xdc_abs]] == 0} { die "src.tcl: 'xdc' is empty (the board needs pin constraints)" }

    set bd [dict get $cfg bd_tcl]
    if {$bd eq ""} {
        dict set cfg bd_abs ""
    } else {
        # The file may not exist yet: a brand-new design has no exported Tcl until its first
        # `export`. Only the release build (`all`) requires it; the other stages warn.
        set bdabs [lindex [check_paths bd_tcl [list $bd] {.tcl} $projdir 0 seen] 0]
        dict set cfg bd_abs $bdabs
        if {![file isfile $bdabs]} {
            if {$stage eq "all"} {
                die "src.tcl: bd_tcl '$bd' does not exist. Run create, build the block design in the GUI, then run export."
            }
            warn "bd_tcl '$bd' does not exist yet: no block design will be created (run export after building it in the GUI)"
        }
    }

    set sim [dict get $cfg sim_sv]
    if {[string trim $sim] ne "" && [string trim [dict get $cfg sim_top]] eq ""} {
        die "src.tcl: 'sim_top' is required when 'sim_sv' is set"
    }
    # sim files are validated but not used by build.tcl (simulation runs elsewhere).
    check_paths sim_sv $sim {.sv .v} $projdir 1 seen

    # --- top ---
    set top [dict get $cfg top]
    if {$top eq ""} {
        if {$bd eq ""} { die "src.tcl: set 'top' (there is no bd_tcl, so there is no default wrapper)" }
        set top ${BD_NAME}_wrapper
    }
    dict set cfg top $top

    # --- warn about files sitting in rtl/ and xdc/ that are not listed ---
    foreach {sub exts key} [list rtl $RTL_EXTENSIONS rtl_abs xdc $XDC_EXTENSIONS xdc_abs] {
        foreach f [find_files [file join $projdir $sub] $exts] {
            if {![info exists seen($f)]} { warn "$f is in $sub/ but not listed in src.tcl (it will NOT be built)" }
        }
    }

    # --- shared board repo ---
    set boards [file normalize [file join $REPO_ROOT $BOARD_REPO_DIR]]
    if {![file isdirectory $boards]} { die "board repo '$boards' not found" }
    dict set cfg boards_abs $boards

    dict set cfg name $name
    dict set cfg projdir $projdir
    return $cfg
}

# Vivado version pin. Only meaningful inside Vivado.
proc check_vivado_version {} {
    global VIVADO_VERSION STRICT_VIVADO_VERSION
    set have [version -short]
    if {$have ne $VIVADO_VERSION} {
        set msg "Vivado $have is running but this repo is pinned to $VIVADO_VERSION"
        if {$STRICT_VIVADO_VERSION} { die $msg } else { warn $msg }
    }
}

proc first_existing {candidates} {
    foreach c $candidates { if {[file exists $c]} { return $c } }
    return ""
}


# #############################################################################
# ##  SECTION 3 -- STUBS FOR FUTURE FEATURES   [STUB]                        ##
# ##                                                                         ##
# ##  Each stub is already called from the right place in the flow. To       ##
# ##  implement one: fill in the body, then remove its key from             ##
# ##  SRC_NOT_YET in SECTION 1.                                              ##
# #############################################################################

# [STUB] IP (src.tcl: ip_xci). Called during assembly, after RTL/XDC and before the block design.
#   Plan: copy each listed ip/<name>/<name>.xci into <project dir>/ip_copy/<name>/ (never edit the
#   committed copy in place), then `add_files -norecurse` it and `generate_target all [get_ips ...]`.
proc stub_add_ip {cfg prjdir} {
    # foreach xci [dict get $cfg ip_xci] { ... }
}

# [STUB] IP export (src.tcl: ip_xci). Called by the export stage, after the block design is written.
#   Plan: copy back ONLY the .xci files listed in ip_xci from the GUI project into the source tree.
proc stub_export_ip {cfg prjdir} {
}

# [STUB] Generics (src.tcl: generics, entries like COUNTER_WIDTH=48). Called once the top is set.
#   Plan: set_property generic {A=1 B=2} [current_fileset]
proc stub_apply_generics {cfg} {
}

# [STUB] Reports. Called after the bitstream is written. Measurements are always recorded, never gated.
#   Plan: open_run impl_1; report_timing_summary -file ...; report_utilization -file ...;
#         report_clock_interaction; report_cdc; report_drc; report_exceptions  -> <release>/out/reports/
proc stub_write_reports {cfg prjdir outdir} {
}

# [STUB] Gates (src.tcl: gates, e.g. {timing_met no_unconstrained}). Called after reports.
#   Plan: one shared proc per gate name; a failed enforced gate exits nonzero but KEEPS the outputs,
#   and the manifest is stamped "FAILED: <gate>".  Also: the --strict option in parse_args.
proc stub_run_gates {cfg prjdir outdir} {
    return {}   ;# list of failed gate names
}

# [STUB] Project-specific checks (src.tcl: verify_tcl). Called after gates.
#   Plan: source the project's verify.tcl in the open implemented design; it reports via `verify_fail`.
proc stub_run_verify {cfg prjdir} {
}

# [STUB] XSA export (needed once PetaLinux / Vitis enter the flow). Called after the bitstream.
#   Plan: write_hw_platform -fixed -include_bit -force <out>/<name>.xsa
proc stub_export_xsa {cfg prjdir outdir} {
}


# #############################################################################
# ##  SECTION 4 -- PROJECT ASSEMBLY AND STAGES   (do not edit casually)      ##
# #############################################################################

# Build the Vivado project. Shared by `create` and `all`, so the GUI project and the
# release build can never drift apart.  Order matters:
#   board repo -> project -> RTL -> XDC -> IP -> block design -> wrapper -> top
proc assemble_project {cfg prjdir} {
    global BD_NAME
    set name  [dict get $cfg name]
    set part  [dict get $cfg part]
    set board [dict get $cfg board_part]
    set top   [dict get $cfg top]

    file mkdir $prjdir

    # Board files come from the shared repo folder, not from a per-user Vivado install.
    set_param board.repoPaths [list [dict get $cfg boards_abs]]

    say "creating project '$name' in $prjdir"
    create_project -force $name $prjdir -part $part
    if {[llength [get_board_parts -quiet $board]] == 0} {
        die "board part '$board' not found in [dict get $cfg boards_abs]. Check board_part in src.tcl and the boards/ folder."
    }
    set_property board_part $board [current_project]
    set actual [get_property PART [current_project]]
    if {$actual ne $part} { die "board_part '$board' uses part '$actual' but src.tcl says part '$part'" }
    set_property target_language Verilog [current_project]

    # Sources are added by REFERENCE (not copied), so edits to rtl/ are seen immediately.
    add_files -norecurse -fileset sources_1 [dict get $cfg rtl_abs]
    add_files -norecurse -fileset constrs_1 [dict get $cfg xdc_abs]

    stub_add_ip $cfg $prjdir

    # bd_tcl set but file not written yet (first-time project): skip the block design and the top.
    set bd_pending [expr {[dict get $cfg bd_abs] ne "" && ![file isfile [dict get $cfg bd_abs]]}]

    if {[dict get $cfg bd_abs] ne "" && !$bd_pending} {
        say "recreating block design from [dict get $cfg bd_abs]"
        uplevel #0 [list source [dict get $cfg bd_abs]]
        if {[lsearch -exact [get_bd_designs -quiet] $BD_NAME] < 0} {
            die "bd_tcl did not create a block design called '$BD_NAME'. The design must be named '$BD_NAME'."
        }
        set bdfile [get_files ${BD_NAME}.bd]
        validate_bd_design
        generate_target all $bdfile
        make_wrapper -files $bdfile -top
        set wrapper [first_existing [list \
            [file join $prjdir $name.gen sources_1 bd $BD_NAME hdl ${BD_NAME}_wrapper.v] \
            [file join $prjdir $name.srcs sources_1 bd $BD_NAME hdl ${BD_NAME}_wrapper.v]]]
        if {$wrapper eq ""} { die "make_wrapper did not produce ${BD_NAME}_wrapper.v" }
        add_files -norecurse -fileset sources_1 $wrapper
    }

    update_compile_order -fileset sources_1
    if {$bd_pending} {
        say "no block design yet, so the top module is not set"
    } else {
        set_property top $top [current_fileset]
        update_compile_order -fileset sources_1
    }
    stub_apply_generics $cfg
}

proc run_ok {run expected} {
    set status [get_property STATUS [get_runs $run]]
    if {![string match "*$expected*" $status]} {
        die "run $run ended with status '$status' (see [get_property DIRECTORY [get_runs $run]]/runme.log)"
    }
}

proc git_info {} {
    global REPO_ROOT
    if {[catch {exec git -C $REPO_ROOT rev-parse HEAD} commit]} { return [list unknown unknown] }
    if {[catch {exec git -C $REPO_ROOT status --porcelain} dirty]} { return [list $commit unknown] }
    return [list $commit [expr {[string trim $dirty] ne "" ? "yes" : "no"}]]
}

proc write_manifest {cfg outdir stage_status} {
    global VIVADO_VERSION
    lassign [git_info] commit dirty
    set fh [open [file join $outdir manifest.txt] w]
    puts $fh "project:      [dict get $cfg name]"
    puts $fh "status:       $stage_status"
    puts $fh "built:        [clock format [clock seconds] -format {%Y-%m-%dT%H:%M:%S%z}]"
    puts $fh "git_commit:   $commit"
    puts $fh "git_dirty:    $dirty"
    if {$dirty ne "no"} {
        puts $fh "NOTE:         built from uncommitted or unknown state -- NOT FOR EXPERIMENT DATA"
    }
    puts $fh "vivado:       [version -short]"
    puts $fh "part:         [dict get $cfg part]"
    puts $fh "board_part:   [dict get $cfg board_part]"
    puts $fh "gates:        none enforced (not implemented yet)"
    close $fh
}

# ---------------------------------------------------------------- stage: check
proc stage_check {cfg} {
    if {[in_vivado]} {
        check_vivado_version
    } else {
        say "not running inside Vivado: tool checks skipped (src.tcl and file checks only)"
    }
    say "check OK: [dict get $cfg name] ([llength [dict get $cfg rtl_abs]] rtl, [llength [dict get $cfg xdc_abs]] xdc)"
}

# --------------------------------------------------------------- stage: create
proc stage_create {cfg force} {
    global BUILD_DIR REPO_ROOT
    set name [dict get $cfg name]
    set guidir [file join $REPO_ROOT $BUILD_DIR $name gui]
    if {[file exists $guidir]} {
        if {!$force} {
            die "$guidir already exists. It may hold unexported GUI changes. Run the export stage first, or pass --force to delete it."
        }
        say "--force: deleting $guidir"
        file delete -force $guidir
    }
    assemble_project $cfg $guidir
    close_project
    say "created. Open in the Vivado GUI: [file join $guidir $name.xpr]"
    say "when done: save the block design, then run the export stage"
}

# --------------------------------------------------------------- stage: export
proc stage_export {cfg} {
    global BUILD_DIR REPO_ROOT BD_NAME PROJ_DIR
    set name [dict get $cfg name]
    set xpr [file join $REPO_ROOT $BUILD_DIR $name gui $name.xpr]
    if {![file isfile $xpr]} { die "no GUI project at $xpr. Run the create stage first." }
    if {[dict get $cfg bd_abs] eq ""} {
        die "src.tcl has no bd_tcl. Add e.g.  set bd_tcl bd/${BD_NAME}_bd.tcl  and run export again."
    }

    say "opening $xpr (close it in the GUI first; the saved .bd on disk is what gets exported)"
    open_project $xpr
    set bds [get_files -quiet *.bd]
    if {[llength $bds] == 0} { die "the project has no block design to export" }
    if {[llength [get_files -quiet ${BD_NAME}.bd]] == 0 || [llength $bds] > 1} {
        die "expected exactly one block design, named '$BD_NAME'. Found: $bds"
    }
    open_bd_design [get_files ${BD_NAME}.bd]

    # Write to a temp file first so a failed export never clobbers the committed script.
    set tmp [file join $REPO_ROOT $BUILD_DIR $name export_tmp.tcl]
    write_bd_tcl -force $tmp
    file mkdir [file dirname [dict get $cfg bd_abs]]
    file copy -force $tmp [dict get $cfg bd_abs]
    file delete -force $tmp
    say "wrote [dict get $cfg bd_abs]"

    stub_export_ip $cfg [file dirname $xpr]
    close_project
    say "review the change with: git diff $PROJ_DIR/$name/[dict get $cfg bd_tcl]"
}

# ------------------------------------------------------------------- stage: all
proc stage_all {cfg} {
    global BUILD_DIR REPO_ROOT BD_NAME JOBS
    set name [dict get $cfg name]
    set top  [dict get $cfg top]
    set rel  [file join $REPO_ROOT $BUILD_DIR $name release]
    set prj  [file join $rel prj]
    set out  [file join $rel out]

    # Start clean so a stale bitstream can never survive a failed run.
    file delete -force $rel
    file mkdir $out

    assemble_project $cfg $prj

    say "synthesis"
    launch_runs synth_1 -jobs $JOBS
    wait_on_run synth_1
    run_ok synth_1 "synth_design Complete"

    say "implementation + bitstream"
    launch_runs impl_1 -to_step write_bitstream -jobs $JOBS
    wait_on_run impl_1
    run_ok impl_1 "write_bitstream Complete"

    # --- collect the two PYNQ files, with matching base names ---
    set bit [file join [get_property DIRECTORY [get_runs impl_1]] $top.bit]
    if {![file isfile $bit]} { die "bitstream not found at $bit" }
    file copy -force $bit [file join $out $name.bit]

    if {[dict get $cfg bd_abs] ne ""} {
        set hwh [first_existing [list \
            [file join $prj $name.gen sources_1 bd $BD_NAME hw_handoff $BD_NAME.hwh] \
            [file join $prj $name.srcs sources_1 bd $BD_NAME hw_handoff $BD_NAME.hwh]]]
        if {$hwh eq ""} { die "hardware handoff ($BD_NAME.hwh) not found under $prj" }
        file copy -force $hwh [file join $out $name.hwh]
    } else {
        warn "no block design, so no .hwh was produced (PYNQ Overlay needs one)"
    }
    foreach ext {bit hwh} {
        set f [file join $out $name.$ext]
        if {[file exists $f] && [file size $f] == 0} { die "$f is empty" }
    }

    # --- future checks (all stubs for now) ---
    stub_write_reports $cfg $prj $out
    set failed [stub_run_gates $cfg $prj $out]
    stub_run_verify $cfg $prj
    stub_export_xsa $cfg $prj $out

    if {[llength $failed] > 0} {
        write_manifest $cfg $out "FAILED: [join $failed {, }]"
        die "gate(s) failed: $failed (outputs kept in $out)"
    }
    write_manifest $cfg $out OK
    say "done. outputs in $out :"
    foreach f [lsort [glob -nocomplain -directory $out *]] { say "  [file tail $f]" }
}


# #############################################################################
# ##  SECTION 5 -- ENTRY POINT                                               ##
# #############################################################################

proc main {} {
    global argv
    lassign [parse_args $argv] projarg stage force
    lassign [resolve_project $projarg] name projdir

    say "project=$name stage=$stage"
    set cfg [load_config $name $projdir $stage]

    # Everything except `check` needs Vivado.
    if {$stage ne "check"} {
        if {![in_vivado]} { die "stage '$stage' must run inside Vivado: vivado -mode batch -source scripts/build.tcl -tclargs ..." }
        check_vivado_version
    }

    switch -- $stage {
        check  { stage_check $cfg }
        create { stage_create $cfg $force }
        export { stage_export $cfg }
        all    { stage_all $cfg }
    }
    global WARN_COUNT
    say "finished with $WARN_COUNT warning(s)"
}

if {[catch {main} err]} {
    puts stderr "\[build\] UNEXPECTED ERROR: $err"
    puts stderr $::errorInfo
    exit 1
}
