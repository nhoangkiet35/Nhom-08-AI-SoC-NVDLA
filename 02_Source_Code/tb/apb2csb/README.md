# NV_NVDLA_CMAC_CORE_mac: UVM Verification

UVM verification of `NV_NVDLA_CMAC_CORE_mac`, one multiply-accumulate (MAC) cell of the NVDLA convolution MAC array (CMAC). The cell multiplies 8 pairs of INT8 operands, masks each lane, adds the 8 products and returns a 19-bit signed sum 3 clock cycles later.

Part of the project **AI SoC architecture using the NVDLA accelerator IP on PYNQ-Z2**. Author: (name).

| | |
|---|---|
| Simulator | Cadence Xcelium 25.03 on EDA Playground (UVM 1.2) |
| Methodology | UVM 1.2, SystemVerilog assertions, functional coverage, testbench-level mutation |
| Scope | `NV_NVDLA_CMAC_CORE_mac` only, both builds (ASIC and FPGA branch of the RTL) |
| Status | Closed for simulation: all runs pass, functional coverage 100%, 17/17 injected faults detected. Designer answers to the open issues are still pending |

> **Basis of the specification.** NVDLA publishes no functional specification for this cell. The spec (`material/`) was reverse-engineered from the RTL and cross-checked with the public NVDLA documentation. Each requirement carries a source code: `D` (stated in the NVDLA documents), `R` (derived from the RTL only), `D+R`, `A` (assumption). A passing run shows that the RTL does what the spec says. It does not show that the design intent is met. That needs the designer's answers to ISSUE-A01 to A12 (Section 8).

## Contents

1. [Results at a glance](#1-results-at-a-glance)
2. [Design under test](#2-design-under-test)
3. [Verification plan](#3-verification-plan)
4. [Testbench architecture](#4-testbench-architecture)
5. [Repository layout](#5-repository-layout)
6. [How to run](#6-how-to-run)
7. [Results](#7-results)
8. [Known issues and limitations](#8-known-issues-and-limitations)
9. [Documents and references](#9-documents-and-references)

## 1. Results at a glance

| Item | Result |
|------|--------|
| Tests | T01 to T08, T10 and T11 pass; T09 is a characterization run |
| Errors | 0 `UVM_ERROR`, 0 `UVM_FATAL`, scoreboard errors 0, SVA failures 0 |
| Coverage | `cg_cycle`, `cg_lane`, `cg_pvld` 100% (single `ALL` run T10 and every T11 run) |
| Random regression | T03 `rand`, seeds 1 to 5, 5/5 pass on both builds |
| Closure run | T11 `allbig`, `ALL_SCALE` 5 (about 95k cycles per run), seeds 1 to 3, 3/3 pass on both builds |
| Build equivalence | Output hash of ASIC equals output hash of FPGA for T11 seeds 1 to 3 (requirement R13) |
| Mutation | Baseline PASS, 17/17 injected faults killed; scoreboard alone 17/17, SVA alone 17/17 (asic build, seed 1) |
| DUT bugs | None found. 10 open questions for the designer (A04 and A06 are info only); the highest risk is in A01, A04/A10 and A12 |

## 2. Design under test

`NV_NVDLA_CMAC_CORE_mac` has 8 lanes. In every cycle a lane `i` contributes the product `P_i = wt_actv_data[i] x dat_actv_data[i]` (signed INT8) when it is qualified:

```
Q_i(n) = wt_actv_pvld[i] & dat_actv_pvld[i] & wt_actv_nz[i] & dat_actv_nz[i]
S(n)   = sum over i of ( Q_i(n) ? P_i(n) : 0 )                 19-bit signed, -130048 .. +131072
V(n)   = dat_actv_pvld[0] & wt_actv_pvld[0]                    lane 0 only
mac_out_pvld(n)  = V(n-3)
mac_out_data(n)  = S(n-3) when mac_out_pvld = 1, otherwise the last result (hold)
```

- There is no wait and no back-pressure: one new input is accepted in every cycle and one result leaves in order, always 3 cycles later.
- The block has two build variants selected by `NVDLA_ASIC`. ASIC: combinational multiply and add, then 3 register stages on the sum. FPGA: stage 1 registers the 8 products, stage 2 two partial sums, stage 3 the final sum. Their ports behave the same (R13).
- `nvdla_core_rstn`, `nvdla_wg_clk`, `cfg_is_wg` and `cfg_reg_en` are not used in the RTL.

### Interface

| Signal | Dir | Width | Description |
|--------|-----|-------|-------------|
| `nvdla_core_clk` | in | 1 | Core clock, all registers use its rising edge |
| `nvdla_wg_clk` | in | 1 | Not used (ISSUE-A03) |
| `nvdla_core_rstn` | in | 1 | Active low by name, not used (ISSUE-A02) |
| `cfg_is_wg`, `cfg_reg_en` | in | 1 | Not used (ISSUE-A03) |
| `dat_actv_data` | in | 64 | 8 lanes of INT8 feature data, lane i in bits `[8i+7:8i]` |
| `dat_actv_nz` | in | 8 | Per-lane flag: data is non-zero |
| `dat_actv_pvld` | in | 8 | Per-lane valid of the data; bit 0 also drives the result valid |
| `wt_actv_data` | in | 64 | 8 lanes of INT8 weights |
| `wt_actv_nz` | in | 8 | Per-lane flag: weight is non-zero |
| `wt_actv_pvld` | in | 8 | Per-lane valid of the weight; bit 0 also drives the result valid |
| `mac_out_data` | out | 19 | Signed sum, valid while `mac_out_pvld` = 1, otherwise holds the last result |
| `mac_out_pvld` | out | 1 | Result valid, equals V three cycles earlier |

### Timing in one table

Cycle n is the cycle in which the inputs are stable after rising edge n. Worked example from the spec (all 8 lanes active unless stated):

| Cycle | Input | S | V | Output at n+3 |
|-------|-------|---|---|---------------|
| 0 | all lanes wt = 2, dat = 3 | 48 | 1 | `pvld` = 1, data = 48 |
| 1 | same, `dat_nz[3]` = 0 | 42 | 1 | `pvld` = 1, data = 42 |
| 2 | idle, random garbage on the buses | - | 0 | `pvld` = 0, data holds 42 |
| 3 | only lane 0 active, wt = dat = -128 | 16384 | 1 | `pvld` = 1, data = 16384 |

### Requirements

Status: **Defined** = follows from the RTL, intent not confirmed. **Open** = needs a designer answer. **Not a DUT property** = environment duty.

| ID | Requirement | Source | Status |
|----|-------------|--------|--------|
| R01 | In every cycle with `mac_out_pvld` = 1, `mac_out_data` = S(n-3) | R | Defined |
| R02 | Operands are INT8 two's complement, result is 19-bit two's complement, range -130048 to +131072, no overflow or saturation | D+R | Defined (A09, A12) |
| R03 | Lane i contributes P_i only if Q_i = 1, otherwise exactly 0 | R | Defined (A08) |
| R04 | `wt_actv_nz[i]` = 0 or `dat_actv_nz[i]` = 0 forces the lane to 0 even if the data bits are non-zero | R | Defined (A08) |
| R05 | `mac_out_pvld` in cycle n equals V(n-3): latency exactly 3, independent of data, no stall | R | Defined (A07) |
| R06 | V(n) uses `dat_actv_pvld[0]` and `wt_actv_pvld[0]` only; bits 1 to 7 qualify their own lane | R | Defined, intent in A01 |
| R07 | A new input is accepted in every cycle, one result per accepted input, in order | D+R | Defined |
| R08 | If V(n) = 0, the data, nz and `pvld[7:1]` inputs of cycle n have no effect on any output | R | Defined (A01) |
| R09 | While `mac_out_pvld` = 0, `mac_out_data` keeps the most recent result | R | Defined (A04, A10) |
| R10 | V(n) = 1 and no qualified lane gives `pvld` = 1 and data = 0 | R | Defined |
| R11 | Outputs change only at the rising edge of the core clock; no combinational path input to output | R | Defined |
| R12 | Only `nvdla_core_clk` clocks the block; `nvdla_wg_clk` has no effect | R | Defined (A03) |
| R13 | ASIC and FPGA builds give identical output sequences and latency | R | Defined (A05) |
| R14 | `nvdla_core_rstn` has no effect; `mac_out_pvld` follows R05 only after 3 clock edges with defined inputs; data is undefined until the first result | R | Assumption, open (A02) |
| R15 | `cfg_is_wg` and `cfg_reg_en` have no effect on the outputs | R | Assumption, open (A03) |
| R16 | Environment rule: pvld lanes equal, nz flags match the data | A | Not a DUT property |

## 3. Verification plan

The full plan is in `material/` (Section 9). Summary:

### Tests

| ID | Test class | Type | Content | Requirements |
|----|------------|------|---------|--------------|
| T01 | `cmac_smoke_test` | Directed | The worked example of the spec: 48, 42, idle with garbage, 16384 | R01, R03, R04, R05, R08, R09 |
| T02 | `cmac_corner_test` | Directed | Extreme pairs (131072, -130048, 129032), nz-masked lanes, nz = 1 with data 0, one lane at a time, alternating signs | R02, R03, R04, R10 |
| T03 | `cmac_rand_test` | Constrained random | 2000 valid items, 30% chance of a 1 to 4 cycle gap before each, data biased to -128, 127, 0, -1, 1; many seeds | R01 to R10 |
| T04 | `cmac_b2b_test` | Random | 3000 valid items back to back | R05, R07 |
| T05 | `cmac_gap_test` | Directed sweep | Two items separated by 0 to 8 idle cycles, clean and with garbage on the buses | R05, R08, R09 |
| T06 | `cmac_nzmask_test` | Random and directed | 3000 items with nz flags independent of the data, then each lane and each nz combination | R03, R04 |
| T07 | `cmac_pvldmix_test` | Random | 4000 raw items with random per-lane pvld, nz and data, including "only lane 0 valid" | R03, R06 |
| T08 | `cmac_idlegarb_test` | Random | 2000 valid items followed by 0 to 3 idle cycles that carry random data | R08 |
| T09 | `cmac_char_test` | Characterization | 3000 items while reset pulses and random `cfg_is_wg` / `cfg_reg_en` toggling run; observation only, not in the regression | R12, R14, R15 |
| T10 | `cmac_all_test` | Union | T01 to T08 in one simulation (coverage is not merged across runs on EDA Playground) | all |
| T11 | `cmac_allbig_test` | Union, repeated | T01, T02, T05, then `ALL_SCALE` repeats of T03, T04, T06, T07, T08 (`+ALL_SCALE=<n>`, default 10) | all |

### Scoreboard checks

| ID | Check | Req |
|----|-------|-----|
| C01 | `mac_out_pvld` in cycle n equals V(n-3) | R05, R06, R08 |
| C02 | When V(n-3) = 1, `mac_out_data` equals S(n-3) from the spec model | R01 to R04, R10 |
| C03 | After the first result, `mac_out_data` does not change while `mac_out_pvld` = 0 | R09 |
| C04 | `mac_out_pvld` is never X or Z; `mac_out_data` is not X when a result is due | R14 |
| C05 | End of test: results observed equal results expected, and at least one result | R07 |
| C06 | A valid result lies in -130048 to 131072 | R02 |
| C07 | Output hash of the ASIC run equals the hash of the FPGA run for the same seed (compared by `run.bash` with `BUILD=both`) | R13 |

The reference model is a 3-deep delay line of V and S plus a hold register, written from the spec (`cmac_util.sv`), not copied from the RTL.

### SVA assertions (interface level)

Enabled after a startup of 6 clock edges (`startup_done`). Each assertion has an independent antecedent counter that is printed at the end (`SVA_SUMMARY` lines), so a vacuous pass is visible.

| ID | Property | Req |
|----|----------|-----|
| A01 | `mac_out_pvld` === V three cycles earlier | R05 to R08 |
| A02 | If V three cycles earlier was 1, `mac_out_data` === S three cycles earlier | R01 to R04, R10 |
| A03 | After the first result, `mac_out_pvld` = 0 implies `mac_out_data` equals its previous value | R09 |
| A04 | `mac_out_pvld` is never unknown | R14 |
| A05 | `mac_out_pvld` = 1 implies `mac_out_data` is not unknown | R14 |
| A06 | `mac_out_data` and `mac_out_pvld` change only in the time step of a rising core clock edge | R11 |
| A07 | A valid result is within -130048 to 131072 | R02 |

### Functional coverage

| Covergroup | Content |
|------------|---------|
| `cg_cycle` | valid or idle; number of qualified lanes 0 to 8; idle gap before a valid item (0, 1, 2, 3, 4 to 7, 8+); length of a back-to-back run (1, 2, 3, 4 to 7, 8+); sum class (min, big negative, small negative, zero, small positive, big positive, max); hold length while `mac_out_pvld` = 0 (1, 2, 3, 4+) |
| `cg_lane` | lane 0 to 7 crossed with why the lane is masked (qualified, weight pvld 0, data pvld 0, weight nz 0, data nz 0); weight class and data class (-128, -1, 0, 1, 127, other) and their cross for qualified lanes; nz flag 0 while the data is non-zero |
| `cg_pvld` | valid or idle crossed with the state of `pvld[7:1]` (all set, all clear, mixed) |

The cross of lane 0 with the pvld causes is excluded (`ignore_bins`) because lane 0 pvld defines V: a valid item cannot have lane 0 unqualified for that reason.

### Mutation plan

17 faults, selected by `+MUT=n` in `cmac_mut.sv`. They are injected in the testbench, not in the RTL: on the inputs, on the outputs, or through a shadow model of the cell ("emulated").

| ID | Fault | Kind |
|----|-------|------|
| M01 | `mac_out_data[0]` stuck at 0 | Output |
| M02 | `mac_out_data[18]` (sign) stuck at 0 | Output |
| M03 | `mac_out_pvld` stuck at 1 | Output |
| M04 | Latency 4 (extra output register) | Output |
| M05 | Latency 2 | Emulated |
| M06 | nz flags ignored | Emulated |
| M07 | `wt_actv_nz[5]` forced to 0 | Input |
| M08 | V built from all 8 pvld bits | Emulated |
| M09 | Data forced to 0 while not valid | Output |
| M10 | Unsigned multiplication | Emulated |
| M11 | Result saturated to 16 bit | Output |
| M12 | Data of lanes 3 and 4 swapped (weights not swapped) | Input |
| M13 | `pvld[7]` ignored | Emulated |
| M14 | `dat_actv_nz` ignored | Emulated |
| M15 | No hold (data follows the pipeline when not valid) | Emulated |
| M16 | Combinational path from `wt_nz[3]` and `dat_nz[3]` to `mac_out_data[0]` | Output |
| M17 | `mac_out_pvld` = X while no result is valid (four-state simulators only) | Output |

`+SVA_OFF` and `+SCB_OFF` switch off one checker, so every kill is attributed to the scoreboard alone, to SVA alone, or to both.

### Exit criteria

| ID | Criterion | Status |
|----|-----------|--------|
| E1 | T01 to T08 pass with 0 errors on both builds | Passed |
| E2 | T03 passes with several seeds on both builds | Passed (seeds 1 to 5) |
| E3 | No assertion A01 to A07 fires and every antecedent counter is non-zero | Passed |
| E4 | Functional coverage 100% or every unreachable bin documented | Passed |
| E5 | Output hash ASIC = FPGA (R13) | Passed (T11 seeds 1 to 3) |
| E6 | Closure run T11 passes | Passed at `ALL_SCALE` 5 |
| E7 | Mutants M01 to M17 detected | Passed (17/17, asic, seed 1) |
| E8 | Designer answers to ISSUE-A01 to A12 | Open |
| E9 | Characterization T09 shows no effect of reset or `cfg_*` | Observed, no effect found |

## 4. Testbench architecture

```
+-------------------------------- cmac_env ---------------------------------+
|                                                                           |
|  cmac_agent                                                               |
|  +-----------+     +--------+                                             |
|  | sequencer |---->| driver |------------------+                          |
|  +-----------+     +--------+                  |                          |
|                                                v                          |
|  cmac_if (interface, SVA A01..A07)                                        |
|  +---------------------------------------------------------------------+  |
|  |  cmac_dut_wrap : mutation layer, selected by +MUT=n                 |  |
|  |  +---------------------------------------------------------------+  |  |
|  |  |  NV_NVDLA_CMAC_CORE_mac  (DUT)                                |  |  |
|  |  +---------------------------------------------------------------+  |  |
|  +---------------------------------------------------------------------+  |
|                                  |                                        |
|                                  v                                        |
|                   +-----------------------------+                         |
|                   | monitor                     |                         |
|                   | (inputs and outputs of      |                         |
|                   |  every clock cycle)         |                         |
|                   +-----------------------------+                         |
|                      |                       |                            |
|        analysis port |                       | analysis port              |
|                      v                       v                            |
|        +---------------------------+  +---------------------------+       |
|        | scoreboard                |  | coverage                  |       |
|        | C01..C06 + output hash    |  | cg_cycle, cg_lane,        |       |
|        |                           |  | cg_pvld                   |       |
|        +---------------------------+  +---------------------------+       |
|                                                                           |
+---------------------------------------------------------------------------+
```

| Component | Role |
|-----------|------|
| Driver | Drives one `cmac_item` per clock through a clocking block; drives a clean idle (all pvld and nz 0) when no item is waiting |
| Sequence item | One cycle of stimulus. Kinds: `K_VALID` (pvld all set), `K_IDLE` (lane 0 not valid), `K_RAW` (random pvld, nz and data). Knobs `nz_cons` (nz matches data) and `idle_clean` (no garbage on idle cycles) |
| Monitor | Samples all inputs and both outputs just before each rising edge and sends one `cmac_cycle` per clock |
| Scoreboard | Keeps a 3-deep history of V and S computed from the inputs with the spec formula; compares each output with the value from 3 cycles earlier (C01 to C06); mixes every output into a hash for C07 |
| SVA (in `cmac_if`) | Cycle-accurate checks A01 to A07 with failure counters and independent antecedent counters |
| Coverage | `cg_cycle`, `cg_lane`, `cg_pvld`, sampled once per monitored cycle |
| Mutation layer | `cmac_dut_wrap` in front of the RTL; selected at run time, pass-through when `+MUT=0` |

Design decision: the expected value comes only from the input side and the spec model, never from the DUT output, so a DUT bug cannot leak into the expected value.

## 5. Repository layout

```
.
├── README.md
├── DUT/
│   └── design.sv                      original NV_NVDLA_CMAC_CORE_mac RTL (417 lines), unmodified
├── tb_code/
│   ├── testbench.sv                   top file: includes cmac_if.sv, cmac_mut.sv, cmac_pkg.sv, tb_top.sv
│   ├── tb_top.sv                      clocks, DUT wrapper, interface, run_test()
│   ├── cmac_if.sv                     interface, spec sum function, assertions A01-A07, counters
│   ├── cmac_mut.sv                    DUT wrapper with mutation layer M01-M17
│   ├── cmac_pkg.sv                    package; imports uvm_pkg and includes the class files below
│   ├── cmac_cycle.sv                  kind enum and cmac_cycle (one monitored cycle)
│   ├── cmac_util.sv                   spec model helpers: is_valid, calc_sum, count_qual, classes
│   ├── cmac_item.sv                   sequence item
│   ├── cmac_driver.sv
│   ├── cmac_monitor.sv
│   ├── cmac_agent.sv
│   ├── cmac_scoreboard.sv             checks C01-C06 and output hash
│   ├── cmac_cov.sv                    cg_cycle, cg_lane, cg_pvld
│   ├── cmac_seq_lib.sv                sequences for T01-T08
│   ├── cmac_env.sv                    environment and PASS/FAIL line
│   ├── cmac_tests.sv                  tests T01-T11
│   ├── run.bash                       regression script (Xcelium, EDA Playground style)
│   └── sanity/                        plain SystemVerilog harness for Verilator (no UVM)
│       ├── run_sanity.sh
│       ├── sanity_tb.sv
│       ├── sva_tb.sv
│       ├── trace_tb.sv
│       └── logs/                      logs of the Verilator runs
└── material/
    ├── spec                           Block Specification, v0.3
    ├── plan                           Verification Plan
    └── report                         Verification Report, v1.0
```

`material/` holds the three documents (export them from the doc tool as PDF or Markdown and rename the entries above). On EDA Playground all files must sit in one flat folder: `DUT/design.sv` goes in the design pane, `tb_code/testbench.sv` in the testbench pane, and the other files of `tb_code/` are found through `include`. `sanity/` is optional and is not uploaded.

## 6. How to run

### EDA Playground

1. Create a project: language SystemVerilog/Verilog, methodology UVM 1.2, simulator Xcelium 25.03. Put `DUT/design.sv` in the design pane and `tb_code/testbench.sv` in the testbench pane. Upload all other `.sv` files of `tb_code/` as extra files (flat folder).
2. Tick **Use run.bash shell script** and paste `run.bash` in the run script box.
3. Edit the variables at the top and press Run:

```bash
STAGE=directed     # directed | feature | rand | allbig | char | mutation
BUILD=asic         # asic | fpga | both
SEED_FROM=1
SEED_TO=3
```

| Variable | Meaning |
|----------|---------|
| `STAGE` | Which group of runs to execute (table below) |
| `BUILD` | `asic` compiles with `-define NVDLA_ASIC`, `fpga` without it, `both` runs the stage on both builds. The mutation stage always uses asic. With `BUILD=both` and `STAGE=allbig` the output hashes of both builds are compared (C07) |
| `SEED_FROM`, `SEED_TO` | Seed range for `rand` and `allbig`. Start from 1 (the earlier mutation sweep with seed 0 was re-run with seed 1) |
| `ALL_SCALE` | Size of T11 (default 10, about 187k cycles, longer than the EDA Playground run time; 5 fits) |
| `MUT_FROM`, `MUT_TO` | Mutant range of one run (1 to 17); slice it if the job is killed |
| `MUT3` | 1 = run each mutant three ways (both checkers, scoreboard only, SVA only); 0 = both checkers only |
| `EXTRA` | Extra simulator options on the same command line, for example `+SVA_OFF` |

| Stage | What it runs |
|-------|--------------|
| `directed` | T01, T02, T05, then ALL (T10) |
| `feature` | T04, T06, T07, T08 |
| `rand` | T03, seeds `SEED_FROM` to `SEED_TO` |
| `allbig` | T11, seeds `SEED_FROM` to `SEED_TO` |
| `char` | T09 (not counted in the regression) |
| `mutation` | Baseline plus M01 to M17 on T10; table with the first checker that fired and the SVA ids |

Use one stage per run to stay under the runtime limit. Each run compiles once per build (`xrun -elaborate`), then runs each test with `xrun -R`, prints a summary table (runs, pass, fail, coverage, hash) and writes `out_summary.txt`. `DRY=1 bash run.bash <stage>` prints the commands without running them. The stage can also be given as an argument: `bash run.bash rand`.

### Single test

```
xrun -R -uvm -uvmhome CDNS-1.2 -sysv -define NVDLA_ASIC \
     DUT/design.sv tb_code/testbench.sv +incdir+tb_code +UVM_TESTNAME=cmac_all_test -svseed 1
```

A passing run prints `RESULT: PASS scb_err=0 sva_fail=0`, then `SCB_SUMMARY`, `SVA_SUMMARY` and `COV` lines and an `OUT_HASH`.

### Plusargs

| Plusarg | Meaning |
|---------|---------|
| `+UVM_TESTNAME=<test>` | `cmac_smoke_test`, `cmac_corner_test`, `cmac_rand_test`, `cmac_b2b_test`, `cmac_gap_test`, `cmac_nzmask_test`, `cmac_pvldmix_test`, `cmac_idlegarb_test`, `cmac_char_test`, `cmac_all_test`, `cmac_allbig_test` |
| `+MUT=<0..17>` | Activate a mutant; 0 = original RTL |
| `+SVA_OFF` | Assertions do not count: scoreboard-only run |
| `+SCB_OFF` | Scoreboard errors are counted but not reported: SVA-only run |
| `+ALL_SCALE=<n>` | Repeats in T11 |
| `-svseed <n>` | Simulator seed |

### Verilator harness (optional, no UVM)

`sanity/` runs the same stimulus idea, the spec model and the mutation layer in plain SystemVerilog. It was used to check the RTL and the spec before the UVM run.

```
cd sanity
export VERILATOR_ROOT=<your Verilator install>
./run_sanity.sh
```

Verilator is two-state, so the X checks (C04, A04, A05, mutant M17) and the startup behaviour are not exercised there. They are covered by the Xcelium runs only.

## 7. Results

### Tests and coverage (Xcelium 25.03)

| Stage / test | Seeds | Builds | Result |
|--------------|-------|--------|--------|
| directed: T01, T02, T05, ALL (T10) | default | asic, fpga | all pass; ALL reaches 100% on all three covergroups |
| feature: T04, T06, T07, T08 | default | asic, fpga | all pass |
| rand (T03) | 1 to 5 | asic, fpga | 5/5 pass on each build |
| allbig (T11, `ALL_SCALE` 5) | 1 to 3 | asic, fpga | 3/3 pass on each build, coverage 100% |
| char (T09) | default | asic, fpga | observation: no effect of reset pulses or `cfg_*` toggling |

The 100% is reached by the union runs T10 and T11; a single focused test covers only part of the bins. There is no IMC on EDA Playground, so coverage of separate runs is not merged.

### Build equivalence (R13)

For T11 seeds 1 to 3 the output hash of the ASIC build equals the hash of the FPGA build. The hashes come from two separate simulations of the same seed, so the comparison also depends on the stimulus being reproducible for a seed.

### SVA

All seven assertions were exercised (antecedent counters above zero) with 0 failures in every passing run. A04, A05 and the X checks run only on a four-state simulator.

### Mutation

Asic build, T10, seed 1. Baseline passes. Every mutant M01 to M17 is killed by the scoreboard alone and by SVA alone; the kill table with the first firing check of each mutant is in the report (Section 9). M17 (X on `mac_out_pvld`) is killed only because Xcelium is four-state.

## 8. Known issues and limitations

### Open questions for the designer

None of these is a confirmed bug. They are RTL behaviour that the NVDLA documents do not describe. The spec follows the RTL; a different designer answer would change the spec first, then the expected values.

| ID | Question | Risk |
|----|----------|------|
| A01 | The result valid uses lane 0 only. Is it guaranteed that all 8 pvld bits are equal upstream? | High: a "no" would turn T07 and C01 results into findings |
| A02 | The reset port is not used. Is reset handled upstream? Should the pipeline flush on reset? | Medium |
| A03 | `nvdla_wg_clk`, `cfg_is_wg`, `cfg_reg_en` are not used. Is that intended in every configuration? | Low |
| A04 | `mac_out_data` holds the last result while not valid (info). Downstream must use `mac_out_pvld` | Medium, see A10 |
| A05 | The FPGA branch is hand-written, the ASIC branch is generated. Can the builds diverge? | Covered by R13 tests |
| A06 | Internal widths are sized for INT8 only (info) | Low |
| A07 | Cell latency 3 against the 7 cycles of the whole CMAC in the NVDLA document | Medium: no CMAC-level test |
| A08 | Meaning of nz and pvld and the masking rule come from the RTL only | Medium |
| A09 | The 19-bit result width is derived from the RTL and the INT8 range | Low |
| A10 | Is the hold behaviour the clock-gating enable? Does any block rely on it? | High together with A04 |
| A11 | Is this RTL the nv_small configuration (8 lanes)? | Low |
| A12 | Operands are treated as signed INT8; the NVDLA document is ambiguous (INT8 or UINT8) | High: wrong sign handling changes every expected value |

### Limitations

1. **The spec is reverse-engineered.** A pass shows that the RTL matches the spec, not that the design intent is met (E8 is open).
2. **Mutation is testbench-level.** The faults are the author's own, not RTL edits; M05, M06, M08, M10, M13, M14, M15 are emulated by a shadow model. The sweep ran on the asic build with one seed.
3. **T11 ran at `ALL_SCALE` 5** (about 95k cycles). `ALL_SCALE` 10 (about 187k cycles) exceeds the EDA Playground run time.
4. **Functional coverage only.** There is no code coverage of the RTL.
5. **No X on the inputs while V = 1.** The startup behaviour (R14) has no mutant and no test without the initial settling time.
6. **No CMAC-level test.** Only the cell latency of 3 is checked, not the 7 cycles of the whole CMAC (A07).
7. **C05 and C07 never fired first.** They are not the first detector of any mutant, so their sensitivity is untested.
8. **Coverage cannot be merged between runs** (no IMC on EDA Playground).

### Optional follow-ups

- Send ISSUE-A01 to A12 to the designer and rerun the affected tests with the answers.
- T12: X on the data buses while V = 0 (should have no effect, R08).
- T13: startup without the initial settling time (R14).
- More seeds for the mutation sweep, and run it on the fpga build.
- Run T11 at `ALL_SCALE` 10 on a local simulator and collect code coverage of the RTL.
- Port `run.bash` to Vivado xsim.

## 9. Documents and references

| Document | Content |
|----------|---------|
| `material/` Block Specification NVDLA-CMAC-MAC-SPEC-001, v0.3 | Interface, timing, requirements R01 to R16 with source codes, ISSUE-A01 to A12, NVDLA cross-reference |
| `material/` Verification Plan | Architecture, tests, checks, assertions, coverage, traceability, mutation plan, exit criteria |
| `material/` Verification Report, v1.0 | Results, SVA cross-checks, mutation table, findings, limits, information still to confirm |

References used by the spec:

1. `NV_NVDLA_CMAC_CORE_mac.v`, NVDLA Open Source Project, NVDLA Open Hardware License.
2. NVDLA Hardware Architectural Specification, Unit Description, Convolution MAC (CMAC): https://nvdla.org/hw/v1/ias/unit_description.html
3. NVDLA Scalability Parameters, nv_small and nv_large: https://nvdla.org/hw/v2/scalability.html

## License

`DUT/design.sv` is the NVDLA RTL and stays under the NVDLA Open Hardware License (see the header of the file). Add a license for the testbench files before publishing.
