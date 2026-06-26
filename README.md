# 3-Stage Pipelined RISC-V (RV32I) Processor
A high-performance, 3-stage pipelined processor implementing the core RISC-V RV32I base integer instruction set architecture (ISA). Made entirely in Verilog, this modular datapath features synchronous pipeline registers, robust hazard resolution, and trace-driven verification.

## Architecture Overview
The processor optimizes instruction throughput by dividing execution into three synchronized pipeline stages - 

1. __Instruction Fetch & Decode (IF/ID):__ Fetches 32-bit instructions from a 4KB word-addressable Instruction Memory (imem). Decodes operation codes, generates control signals, resolves 32-bit immediate values, and reads from the register file.
2. __Execute (EX):__ Computes arithmetic and logical operations via the ALU. Evaluates branch conditions and calculates target addresses, generating pipeline flush/stall signals when branches are taken.
3. __Writeback (WB):__ Interfaces with a 4KB Data Memory (dmem). Handles byte-aligned loads (LB, LH, LW, LBU, LHU) and stores (SB, SH, SW). Writes computed ALU results or memory data back to the register file.


## Key Hardware Features

- __Operand Forwarding & Hazard Resolution:__ Implements bypass logic to resolve Read-After-Write (RAW) data hazards, ensuring the execute stage always computes with the most recent register values without stalling.
- __Memory Collision Handling:__ Data memory features byte-level forwarding to seamlessly handle same-cycle read-after-write operations.
- __Precise Branch Control:__ Employs a sophisticated two-cycle stall mechanism in the Writeback stage to flush the pipeline when a branch is taken, preventing incorrect instruction execution.
- __Byte-Aligned Memory Access:__ Fully supports sub-word memory operations using write strobes and sign/zero-extension logic for loads and stores.


## Verification & Simulation
The processor's functionality is rigorously verified using Vivado. Rather than relying solely on visual waveform inspection, the verification environment utilizes Trace-Driven Testbenches with File I/O.

### Running Simulations (Vivado)
1. Clone the repository and add the rtl/ and sim/ directories to your simulation tool.
2. Ensure the memory initialization files (imem.hex, dmem.hex) and trace files (inputs.txt, execute_output.txt) are placed in your working simulation directory.
3. Module-Level Testing: Run tb_execute.v, tb_IF_ID.v, or tb_wb.v. These testbenches read input states from text files, clock the specific module, and write the outputs to a new text file to compare against expected pipeline states.
4. Top-Level Testing: Compile and simulate tb_pipeline.v to observe the fully integrated datapath executing the instruction hex file.