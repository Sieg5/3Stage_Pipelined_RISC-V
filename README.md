# 3-Stage Pipelined RISC-V Core

A 32-bit RISC-V core in Verilog with a three-stage pipeline, operand forwarding and byte-addressable memory access. It implements the RV32I base integer instructions, except ECALL and EBREAK. A self-checking testbench covers 28 instruction and hazard cases, and all of them pass. The core has also been taken through to a chip layout in the open-source SKY130 (130 nm) process.

## Pipeline

| Stage | What it does |
|---|---|
| Fetch and decode (IF/ID) | Reads the instruction, builds the immediate and generates control signals |
| Execute (EX) | Reads registers with forwarding, runs the ALU, resolves branches and calculates memory addresses |
| Writeback (WB) | Formats load data, drives stores and writes the register file |

Instruction and data memories (4 KB each) sit outside the core and have a one-cycle read latency.

## Hazards

- **Data hazards:** a result in WB is forwarded to either source operand in EX, including load data. Back-to-back dependent instructions run without a stall.
- **Control hazards:** branches and jumps resolve in EX. When one is taken, the two instructions fetched after it are cancelled, including any register write or store.
- **Memory:** a load that follows a store to the same word gets the new data, merged byte by byte.

## Supported instructions

| Group | Instructions |
|---|---|
| Arithmetic and logic | ADD, SUB, AND, OR, XOR, SLT, SLTU, SLL, SRL, SRA and their immediate forms |
| Upper immediate | LUI, AUIPC |
| Loads and stores | LB, LH, LW, LBU, LHU, SB, SH, SW |
| Control flow | BEQ, BNE, BLT, BGE, BLTU, BGEU, JAL, JALR |
| Ordering | FENCE, treated as a NOP because the core is in-order |

Any other opcode, including ECALL and EBREAK, sets the `exception` output. There are no trap handlers or CSRs, and misaligned loads and stores are not supported.

## Verification

`Full_Pipeline/tb_core_tests.v` loads a short program for each test, runs it from reset, and compares registers with the expected values. It covers:

- forwarding to each operand, and use of `x0`
- signed and unsigned shifts, including shift amounts above 31
- stores next to other instructions, back-to-back store and load, and load-then-use
- taken and untaken branches, and stores cancelled by a branch

These tests exposed five bugs that the earlier module-level traces had missed:

| Bug | Cause | Fix |
|---|---|---|
| Stores went to the wrong address | The address was captured one cycle late, from the next instruction | Capture address, data and control in the same cycle |
| Stale second operand | Forwarding existed only for the first operand | Add the same forwarding path to the second |
| `x0` undefined as second operand | The register array has no entry 0 | Return zero explicitly |
| SRA and SRAI shifted in zeros | One unsigned branch of a `? :` made the whole expression unsigned | Compute the signed shift on its own wire |
| Wrong result for shifts above 31 | The full 32-bit operand was used | Use only the low five bits |

## Chip layout

The core was taken from Verilog to a finished layout with LibreLane, an open-source place-and-route flow. The memories are not part of the layout.

![Layout of the core in SKY130](Layout/layout.png)

| Result | Value |
|---|---|
| Clock | 16 MHz (62.5 ns) |
| Setup and hold timing | No violations in all nine corners (slow, typical and fast conditions, each with three wiring estimates) |
| Smallest setup margin | 5.2 ns (slow transistors, 100 °C, 1.60 V) |
| DRC, LVS and antenna errors | 0 |
| Die size | 0.49 mm × 0.50 mm |
| Registers | 1,266 |
| Estimated power | 5.0 mW (typical corner, 1.80 V, 25 °C) |

The slowest path takes data arriving from memory, forwards it into the address calculation and sends the result out as the next memory address. The 32-bit addition takes most of that time, because the carry passes from bit to bit.

**Known limits:** some nets switch more slowly than the recommended limit, so the flow still reports max slew and max capacitance warnings. Power is the tool's estimate, not a measurement or a simulation of a real program.

To repeat it, run `librelane config.json` inside `Layout`. The layout was placed and routed with a 50 ns clock target, then checked at 62.5 ns, so a fresh run will give slightly different numbers.

## Run it

**Vivado:** add the Verilog files from every folder, set `tb_core_tests` as the simulation top, run the simulation, then enter `run all` in the Tcl console.

**Icarus Verilog:**

```bash
cd Full_Pipeline
iverilog -g2012 -o core_tests -I ../IF_ID -I ../Ex -I ../Wb tb_core_tests.v pipeline.v ../Mem/memory.v
vvp core_tests
```

Warnings about missing `.hex` files are harmless here, because the testbench loads its own programs.

| Folder | Contents |
|---|---|
| `IF_ID`, `Ex`, `Wb` | Pipeline stages with module-level testbenches |
| `Mem` | Instruction and data memories |
| `Full_Pipeline` | Top-level core and full-core testbenches |
| `Layout` | Place-and-route settings and layout picture |
