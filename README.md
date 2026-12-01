# RISC-V processor project

A 32-bit RISC-V processor implemented in SystemVerilog, developed in stages from an ALU and register file to a CPU, memory system, and FPGA demonstration. The design targets the RV32I instruction set and includes example bare-metal firmware.

## Design overview

The CPU in `Milestone_3` combines a controller and datapath. The datapath contains the program counter, instruction decoder, register file, ALU, and memory interface. A multicycle controller sequences instruction fetch and execution, with an additional state for loads and stores. The memory interface uses a `mem_ready` handshake and byte write enables.

The instruction decoder covers arithmetic and logical operations, shifts, loads and stores, conditional branches, jumps, LUI, and AUIPC. This is a student design targeting RV32I; the presence of these instructions does not imply full ISA compliance or support for privileged features.

`Milestone_4/complete_system.sv` connects the CPU to the memory system. The FPGA top level adds a clock divider and displays the program counter and most recent memory write. Switch 0 releases the active-low reset; LEDs expose the clock, reset, memory read and write enables, and ready signal.

## Repository layout

| Path | Contents |
| --- | --- |
| `cpu_pkg.sv` | Shared CPU instruction and control definitions |
| `Milestone_1/` | ALU, FPGA wrapper, and testbenches |
| `Milestone_2/` | Register file, memory block, initialization data, and testbenches |
| `Milestone_3/Blocks/` | CPU controller, datapath, and major functional blocks |
| `Milestone_3/Subblocks/` | Decoders, multiplexers, registers, and other building blocks |
| `Milestone_3/testbench/` | CPU tests for manual, memory, random, and corner-case scenarios |
| `Milestone_3/Pdfs/` | Milestone documentation and datapath diagrams |
| `Milestone_4/` | Integrated system, FPGA top level, firmware, and testbench |
| `Hardware/constraints/urbana.xdc` | FPGA pin and timing constraints |

Each milestone also contains its design PDF under its `pdfs` or `Pdfs` directory. Memory initialization files (`.coe` and `.mif`) are included where used by the design and tests.

## Firmware

The example firmware in `Milestone_4/firmware/` is built for `rv32i` with the `ilp32` ABI. It calculates a value, writes it to address `0xA000`, and then loops. With a RISC-V bare-metal toolchain installed, build it from that directory:

```sh
make
```

To regenerate the Vivado memory initialization file, run `bash elf2coe.sh` after building. The script uses `objcopy`, `truncate`, `xxd`, and `awk` and creates a 64 KiB COE image. `make clean` removes the compiled firmware outputs.

## Simulation and FPGA work

SystemVerilog testbenches are provided with the relevant milestones. Compile `cpu_pkg.sv` before modules that import it, together with the relevant blocks, subblocks, and testbench for the configuration being tested. The integrated memory and FPGA designs depend on Vivado memory IP and board-support modules; recreate or supply those dependencies in the Vivado project before building or simulating the complete system. The generated Vivado simulation models and project files are intentionally not tracked.

Generated simulation libraries, waveforms, Vivado project output, and compiled firmware are excluded by `.gitignore`.
