# Computer Hardware Design: Pipelined Datapath
 
A Verilog project that builds digital hardware from the ground up: it starts with basic logic gates and ends with a working pipelined datapath with an ALU and data forwarding. All components are written in Verilog and verified in simulation (Icarus Verilog / EDA Playground).
 
## Overview
 
The project covers the core building blocks of a simple processor datapath, and then connects them into a pipeline.
 
![Pipeline diagram](docs/pipeline.svg)
 
**How the pipeline works:**
 
1. A request arrives: a memory address, an ALU operation code and a second operand.
2. The address is used to read data from memory.
3. The ALU applies the selected operation to the data from memory (operand `a`) and the second operand (`b`).
4. The result is written back to the same memory address.
 
Every stage is synchronized to the clock, so one clock cycle moves data one stage forward. The address, the operation code and the second operand are stored in pipeline registers and travel together with the data through each stage. This way, when a new request enters the pipeline, the operation still in progress writes its result to its **own** address and is not affected by the new request. One new request can enter on every clock cycle.
 
### Inputs
 
| Port | Width | Meaning |
|---|---|---|
| `addr_in` | 8 bit | Address of the memory cell to read and update (the memory has 16 cells, so use `0`-`15`) |
| `op_in` | 3 bit | ALU operation (see the table below) |
| `b_in` | 8 bit | Second ALU operand. The first one is read from memory |
 
### Stages
 
| Stage | What happens |
|---|---|
| **S1** | The address, operation and operand `b` are captured in registers. The address is compared with the address in S4 (hazard check for `mux1`). |
| **S2** | The memory is read (synchronous read, the data appears at the end of the stage). `mux1` and `mux2` choose between the memory value and a forwarded result. |
| **S3** | The first operand is ready in `data_s3_reg`. The address, operation and `b` are carried along. |
| **S4** | `mux3` selects the ALU input `a`, the ALU computes the result, and the result and address are registered. The result is written to memory on the next clock edge. |
| **S5** | A copy of the S4 result, used for forwarding in S2 (`mux1`). |
 
## ALU
 
The ALU is a combinational module with a parameterizable width (`WIDTH = 8` by default). The operation is selected by the 3-bit `op` code:
 
| `op` | Operation | Result |
|---|---|---|
| `000` | ADD | `a + b` |
| `001` | SUB | `a - b` |
| `010` | AND | `a & b` |
| `011` | OR | `a \| b` |
| `100` | XOR | `a ^ b` |
| `101` | NOT | `~a` |
| `110` | SHL | `a << 1` |
| `111` | SHR | `a >> 1` |
 
The operation code and operand `b` pass through the same number of pipeline registers as the address (`op_s1_reg` → `op_s2_reg` → `op_s3_reg`, and the same for `b`), so they always arrive in S4 together with the data they belong to.
 
## Data hazards
 
Because several operations are in the pipeline at the same time, a **read-after-write (RAW) hazard** can occur: a new request reads an address whose previous result has not been written back to memory yet, so the read would return stale data.
 
For example, with two consecutive requests to address `3`, the second one reads the memory before the first one has finished and written its result.
 
**How it is resolved: address comparison + forwarding (bypassing).**
Each address travels through the pipeline registers together with its data, so the address of every in-flight operation is always known. Comparators check whether a stage works on the same address as the operation in S4. If it does, a multiplexer takes the freshest value directly from a later stage instead of the stale one:
 
| Mux | Same address in | Check | Forwarded value | Instead of |
|---|---|---|---|---|
| `mux1` (S2) | S1 and S4 | `hazard_s1_s4`, registered by `use_s5_fwd_reg` | `result_s5` | `rdata_s2` (memory) |
| `mux2` (S2) | S2 and S4 | `addr_s2 == addr_s4` | `result_s4` | `data_s2` |
| `mux3` (S4) | S3 and S4 | `addr_s3 == addr_s4` | `result_s4` | `data_s3` (as ALU input `a`) |
 
Which mux handles a request depends on how many requests are between it and the previous request to the same address:
 
| Requests in between | Handled by |
|---|---|
| none (back to back) | `mux3` |
| one | `mux2` |
| two | `mux1` |
| three or more | no hazard: the memory has already been updated |
 
This way the pipeline never has to stall: every operation always works with the most recent value for its own address, and the throughput stays at one request per clock cycle.
 
## Simulation
 
The testbench sends one request per clock cycle and covers all three hazard cases. The expected value of `result_s4` for each request (verified in simulation):
 
| # | Address | Operation | `b` | Result | Case |
|---|---|---|---|---|---|
| 1 | 1 | ADD | 5 | 5 | |
| 2 | 2 | ADD | 3 | 3 | |
| 3 | 1 | ADD | 2 | 7 | one request in between (`mux2`) |
| 4 | 1 | ADD | 1 | 8 | back to back (`mux3`) |
| 5 | 2 | ADD | 4 | 7 | two requests in between (`mux1`) |
| 6 | 3 | ADD | 10 | 10 | |
| 7 | 3 | SUB | 4 | 6 | back to back (`mux3`) |
| 8 | 3 | AND | 3 | 2 | back to back (`mux3`) |
| 9 | 1 | SUB | 1 | 7 | no hazard |
 
## Notes and limitations
 
- **No "valid" signal.** The pipeline executes whatever is on the inputs on every clock cycle. When there is nothing to do, feed a harmless operation (for example `ADD` with `b = 0`), otherwise the last request is repeated.
- **Address range.** The memory has 16 cells and 4-bit address ports, but the hazard comparators compare all 8 bits of the address. Keep addresses in the range `0`-`15`, otherwise two addresses that differ only in the upper bits would address the same cell without being detected as a hazard.
- **Timing.** In S4 the forwarding mux and the ALU are in series, so this stage sets the maximum clock frequency. This is fine for the current operations (add, subtract, logic, shifts). A slow operation such as multiplication would need its own stage or a multi-cycle design with stalls.
 
## Components
 
- **Basic logic gates**: AND, OR, NOT, NAND, NOR, XOR, XNOR
- **Arithmetic**: half adder and full adder
- **Sequential logic**: D flip-flops (parameterizable width), which store a value and pass it on at the clock edge, and registers built from them
- **Counter**: counts clock cycles
- **Memories**: synchronous and asynchronous, each with single-port and dual-port variants
- **ALU**: 8 arithmetic and logic operations selected by a 3-bit code
- **Pipeline**: connects all of the above (input, memory read, ALU operation, memory write) and resolves data hazards with forwarding
 
## Project structure
 
```
computer-design-2026/
├── README.md
├── .gitignore
├── docs/           # Diagrams (pipeline.svg)
├── gates/          # Basic logic gates + testbenches
├── adders/         # Half adder, full adder
├── memories/       # Sync/async, single-port/dual-port memories
├── pipeline/       # Pipeline: input -> read -> ALU -> write
├── alu.v           # Arithmetic Logic Unit
├── d_flip_flop.v   # D flip-flop
└── counter.v       # Counter
```
 
Design files are named `<name>.v` and their testbenches `tb_<name>.v`.
 