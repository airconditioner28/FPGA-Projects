# =========================================================
# Vivado Project Build Script
# =========================================================

# 1. Set Project Variables (CHANGE THESE TO MATCH YOUR PROJECT)
# ---------------------------------------------------------
set project_name "led_counter_project"
set part_number  "xc7z020-1clg400c"      ; # Find this in Vivado when creating a GUI project
set top_module   "led_counter"     ; # The name of your top-level Verilog/VHDL module

# 2. Define Directory Paths (Leave these alone if using standard structure)
# ---------------------------------------------------------
set build_dir "./build"
set src_dir   "./src"
set xdc_dir   "./xdc"
set ip_dir    "./ip"
set bd_dir    "./bd"

# 3. Create the Project
# ---------------------------------------------------------
# The -force flag overwrites the build directory if it already exists
puts "Creating project ${project_name}..."
create_project -force $project_name $build_dir -part $part_number

# 4. Add Source Files (.v, .sv, .vhd)
# ---------------------------------------------------------
if {[file isdirectory $src_dir]} {
    puts "Adding source files from ${src_dir}..."
    add_files $src_dir
} else {
    puts "WARNING: Source directory ${src_dir} not found."
}

# 5. Add Constraint Files (.xdc)
# ---------------------------------------------------------
if {[file isdirectory $xdc_dir]} {
    puts "Adding constraints from ${xdc_dir}..."
    add_files -fileset constrs_1 $xdc_dir
}

# 6. Add IP Cores (.xci) - Uncomment if you have IPs
# ---------------------------------------------------------
# if {[file isdirectory $ip_dir]} {
#     puts "Adding IP cores from ${ip_dir}..."
#     # We use glob to find all .xci files inside the ip directory
#     set ip_files [glob -nocomplain ${ip_dir}/*/*.xci ${ip_dir}/*.xci]
#     if {[llength $ip_files] > 0} {
#         read_ip $ip_files
#         # Optional: Upgrade IPs if they were made in an older Vivado version
#         # upgrade_ip [get_ips]
#     }
# }

# 7. Add Block Designs (.bd) - Uncomment if you have block designs
# ---------------------------------------------------------
# if {[file isdirectory $bd_dir]} {
#     puts "Adding Block Designs from ${bd_dir}..."
#     set bd_files [glob -nocomplain ${bd_dir}/*/*.bd ${bd_dir}/*.bd]
#     if {[llength $bd_files] > 0} {
#         read_bd $bd_files
#     }
# }

# 8. Set Top Module and Update Compile Order
# ---------------------------------------------------------
puts "Setting top module to ${top_module}..."
set_property top $top_module [current_fileset]
update_compile_order -fileset sources_1

# 9. Finish
# ---------------------------------------------------------
puts "========================================================="
puts "Project build complete! Open ${build_dir}/${project_name}.xpr in Vivado."
puts "========================================================="
