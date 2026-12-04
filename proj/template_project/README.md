# template_project

A working "hello world" for the PYNQ-Z2: a Zynq PS talks over AXI-Lite to a small register
block, and a free-running counter blinks the four LEDs. Copy this folder to start a new project.

| Register | Offset | Access | Meaning |
|---|---|---|---|
| ID | 0x00 | RO | `0x4C414231` ("LAB1"): proves the right bitstream is loaded |
| SCRATCH | 0x04 | RW | read back whatever you wrote |
| COUNTER | 0x08 | RO | live free-running counter |

## Files

| File | What it is | Edit it when... |
|---|---|---|
| `src.tcl` | project description read by `scripts/build.tcl` | you add or remove files |
| `rtl/regs.v` | AXI4-Lite register block | you add registers |
| `rtl/top.v` | counter + LEDs; added to the block design as a module reference | you change the logic |
| `xdc/pins.xdc` | pin assignments | you add external ports |
| `xdc/timing.xdc` | clocks and timing exceptions | you add clocks or exceptions |
| `bd/system_bd.tcl` | exported block design | **never by hand**: written by the `export` stage |
| `sim/test_regs.py` | Cocotb test | you change the register map |
| `sw/board_check.py` | on-board smoke test (PYNQ) | you change the register map |

## Test without hardware

    pip install -r requirements.txt    # inside a venv, plus Icarus Verilog (iverilog)
    pytest proj/template_project/sim

Setup details, options and troubleshooting are in [`sim/simulate-project.md`](sim/simulate-project.md).

## Running the Vivado commands

Run every `vivado ...` command from inside the repo's `build/` folder. Vivado writes
`vivado.log`, `vivado.jou` and `.Xil/` into the folder it starts in, and `build/` is git-ignored.
Only the path to the script changes (`../scripts/build.tcl`); the project argument stays
relative to the repo root.

    # Linux / Git Bash                 # PowerShell
    mkdir -p build && cd build         mkdir build -Force; cd build

Vivado must be on your PATH, and `vivado -version` must print the version pinned in
`scripts/build.tcl` (currently 2025.2). The `pytest` command above runs from the repo root.

To run this from Quantum-FPGA/build:
To do this in VSCode PowerShell, add Vivado to path permanently: `[Environment]::SetEnvironmentVariable("Path", "C:\AMDDesignTools\2025.2\Vivado\bin;" + [Environment]::GetEnvironmentVariable("Path", "User"), "User")`
   Or temporarily: `$env:Path = "C:\AMDDesignTools\2025.2\Vivado\bin;" + $env:Path`
   Check with `vivado -version`

## First-time setup: create the block design once

`bd/system_bd.tcl` does not exist until someone builds the block design and exports it.
From `build/`:

1. From `build/`: `vivado -mode batch -source ../scripts/build.tcl -tclargs proj/template_project create`
   (Warns that `bd_tcl` does not exist yet; that is expected. Add `--force` at the end to delete the old template project.)
2. Open `build/template_project/gui/template_project.xpr` in the Vivado GUI.
3. Create Block Design, named exactly `system`.
4. Add **ZYNQ7 Processing System**, then **Run Block Automation** (applies the PYNQ-Z2 preset).
5. Right-click the canvas, **Add Module...**, choose `top`. Then **Run Connection Automation**
   to wire `s_axi` to the PS (adds the AXI interconnect and resets).
6. Right-click the `led` port, **Make External**, and rename the external port to `led`
   (it must match `xdc/pins.xdc`).
7. **Validate Design**, **Save Block Design**, close the project.
8. From `build/`: `vivado -mode batch -source ../scripts/build.tcl -tclargs proj/template_project export`
9. Commit `bd/system_bd.tcl`. From now on `all` works from a clean checkout.

## Build and run

From `build/`:

    vivado -mode batch -source ../scripts/build.tcl -tclargs proj/template_project all

Copy `build/template_project/release/out/template_project.bit` **and** `.hwh` to the board
(same folder, same base name), then on the board: `python3 board_check.py template_project.bit`.
