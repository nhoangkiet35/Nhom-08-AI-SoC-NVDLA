# NV_NVDLA_apb2csb: UVM Verification

UVM verification of `NV_NVDLA_apb2csb`, the APB-to-CSB bridge of the NVDLA nv_small accelerator. It is the only path the CPU uses to configure NVDLA, so a bug here blocks every register access.

Part of the project **AI SoC architecture using the NVDLA accelerator IP on PYNQ-Z2** (group 8). Author: Thiều Thành Trung. Supervisor: Huỳnh Nhựt Hải.

| | |
|---|---|
| Simulator | Cadence Xcelium 25.03 on EDA Playground |
| Methodology | UVM 1.2, SystemVerilog assertions, functional coverage |
| Scope | `NV_NVDLA_apb2csb` only (the Vivado AXI APB Bridge is out of scope) |
| Status | Closed: all runs pass, `cg_xfer` and `cg_reset` 100%, 11/11 injected faults detected |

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
| Tests | T01 to T06 pass; T07 is a characterization run |
| Errors | 0 `UVM_ERROR`, 0 `UVM_FATAL`, scoreboard `errors=0`, 0 SVA failures |
| Coverage | `cg_xfer` 100%, `cg_reset` 100% (single `ALL` run and ten `all_big` seeds) |
| Random regression | `rand` 10/10, `rand_reset` 10/10, `slow` 10/10, `all_big` 10/10 seeds pass |
| Mutation | Baseline PASS, 11/11 injected faults killed (scoreboard alone 11/11, SVA alone 9/11) |
| DUT bugs | None found. Risk ISSUE-A01 (read latency 0) is documented and unconfirmed against the real NVDLA |

## 2. Design under test

`NV_NVDLA_apb2csb` converts an APB transfer into a CSB request and returns CSB read data to the APB master. It is an APB slave toward the CPU and a CSB master toward NVDLA. Both sides share `pclk`.

- The APB address is a byte address; the CSB address is the 16-bit word address `paddr[17:2]` (256 KB register space). Bits `[1:0]` and `[31:18]` are ignored, so addresses that differ only there alias to the same register.
- Writes are posted (`csb2nvdla_nposted` = 0). There is no `pslverr`.
- The only state is one flag, `rd_trans_low`: a read request was accepted and its data has not returned yet. Everything else is combinational.

### Interface

| Signal | Dir | Width | Description |
|--------|-----|-------|-------------|
| `pclk` | in | 1 | Shared clock |
| `prstn` | in | 1 | Asynchronous reset, active low |
| `psel`, `penable`, `pwrite` | in | 1 | APB control |
| `paddr` | in | 32 | APB byte address, bits `[17:2]` used |
| `pwdata` | in | 32 | APB write data |
| `prdata` | out | 32 | APB read data (wired from `nvdla2csb_data`) |
| `pready` | out | 1 | APB ready, 0 makes the master wait |
| `csb2nvdla_valid` | out | 1 | CSB request valid |
| `csb2nvdla_ready` | in | 1 | NVDLA accepts the request |
| `csb2nvdla_addr` | out | 16 | Word address `paddr[17:2]` |
| `csb2nvdla_wdat` | out | 32 | Write data |
| `csb2nvdla_write` | out | 1 | 1: write, 0: read |
| `csb2nvdla_nposted` | out | 1 | Always 0 |
| `nvdla2csb_valid` | in | 1 | Read data valid (one-cycle pulse, no back-pressure) |
| `nvdla2csb_data` | in | 32 | Read data |

### Timing in one table

Cycle 0 is the first ACCESS cycle. L is the read latency (cycles from request accepted to `nvdla2csb_valid`).

| Event | Cycle |
|-------|-------|
| Write: `csb2nvdla_valid` = 1 | 0, held until `csb2nvdla_ready` = 1 |
| Write: `pready` = 1 (transfer ends) | w = earliest ACCESS cycle with `csb2nvdla_ready` = 1 (w = 0: no wait; each cycle with `ready` = 0 adds one wait cycle) |
| Read: request accepted, flag set at next edge | a = earliest ACCESS cycle with `csb2nvdla_ready` = 1 (a = 0 if no wait) |
| Read: `csb2nvdla_valid` = 0 while waiting | a + 1 until data returns |
| Read: `nvdla2csb_valid` = 1, `pready` = 1 | a + L |
| Flag cleared | a + L + 1 |
| Idle or SETUP | `csb2nvdla_valid` = 0, `pready` = 1 |

The full specification is `docs/spec_apb2csb_en.md`.

### Requirements

| ID | Requirement |
|----|-------------|
| R01 | Each completed APB transfer produces exactly one accepted CSB request: none lost, none duplicated |
| R02 | `write` = `pwrite`, `addr` = `paddr[17:2]`, `nposted` = 0; bits `[31:18]` and `[1:0]` have no effect |
| R03 | `csb2nvdla_wdat` = `pwdata`, unchanged |
| R04 | Read: `prdata` = `nvdla2csb_data` in the cycle `nvdla2csb_valid` = 1 |
| R05 | A read of a location just written returns the written value (system property of the fake slave) |
| R06 | An accepted read is not re-issued while waiting for data; the flag blocks only reads |
| R07 | `csb2nvdla_valid` is high only in the ACCESS phase |
| R08 | `pready` is combinational: write = `csb2nvdla_ready`, read = `nvdla2csb_valid`; idle and SETUP = 1 |
| R09 | Reset is asynchronous and clears the flag; after release the first read issues its request and completes |
| R10 | NVDLA returns read data at least 1 cycle after the request is accepted (assumption, open) |

## 3. Verification plan

The full plan is `docs/verification_plan_apb2csb.md`. Summary:

### Tests

| ID | Test class | Type | Content |
|----|------------|------|---------|
| T01 | `apb2csb_basic_test` | Directed | One write then one read; smoke test |
| T02 | `apb2csb_rand_test` | Constrained random | 300 commands, aligned addresses, 60% back-to-back, data often `0` and `0xFFFF_FFFF`; many seeds |
| T03 | `apb2csb_corner_test` | Directed | Address corners, aliasing (`0xFFFC_0004` to `0x0004`), data `0` and `0xFFFF_FFFF`, unwritten cell, 20 back-to-back pairs |
| T04 | `apb2csb_reset_test` | Directed | Reset when idle, in a write ACCESS, while waiting for read data |
| T04b | `apb2csb_rand_reset_test` | Random | 60 random resets per run covering four reset kinds (idle, in write, in read, in SETUP) |
| T05 | `apb2csb_b2b_fast_test` | Directed | 100 write-read pairs with no idle cycles |
| T06 | `apb2csb_slow_test` | Constrained random | `ready` 20%, read latency 20 to 30 |
| T07 | `apb2csb_lat0_test` | Directed (optional) | Read latency 0; characterizes ISSUE-A01, `HANG observed` is expected |
| ALL | `apb2csb_all_test` | Union | T01, T03, T02, T05, T06, reset scenarios and random resets in one simulation |
| ALL big | `apb2csb_all_big_test` | Union, 10x | `ALL` with 10x traffic (`+ALL_SCALE=<n>`) |

### Scoreboard checks

| ID | Check | Req |
|----|-------|-----|
| C01 | CSB `write`, `addr`, `nposted` match the paired APB transfer | R02 |
| C02 | `csb2nvdla_wdat` = `pwdata` | R03 |
| C03 | `prdata` equals the data the responder returned | R04 |
| C04 | Read-back returns the model value (unwritten cell returns the address-derived value, alias works) | R02, R05 |
| C05 | Each APB transfer pairs with exactly one CSB request, in order | R01 |
| C06 | No second request is accepted while waiting for read data | R06 |
| C07 | `pready` ends a write only after `ready`, and a read in the `nvdla2csb_valid` cycle | R08 |
| C08 | After reset: `valid` = 0, `pready` = 1; interrupted transfers leave no entry | R09 |
| C09 | End of test: APB transfer count equals CSB request count | R01 |
| C10 | Watchdog: `pready` arrives within the expected maximum | R06, R10 |

### SVA assertions (interface level)

| ID | Property | Req |
|----|----------|-----|
| A01 | When `csb2nvdla_valid` = 1: `write` = `pwrite` and `addr` = `paddr[17:2]` | R02 |
| A02 | `csb2nvdla_valid` only when `psel` and `penable` | R07 |
| A03 | `csb2nvdla_nposted` always 0 | R02 |
| A04 | No read re-issue while waiting for data | R06 |
| A05 | `pready` = `csb2nvdla_ready` on writes, `nvdla2csb_valid` on reads | R08 |
| A06 | Idle behavior, first read after reset issues a request, no X on control outputs | R09 |
| A07 | NVDLA does not return data in the request cycle (environment check) | R10 |
| A08 | Data only while a read is pending (environment check) | ISSUE-A02 |

### Functional coverage

`cg_xfer`: direction, target unit, address page, upper and low address bits, wait cycles, idle gap, data class, and crosses of direction with wait and gap. `cg_reset`: reset when idle, in write, in read, in SETUP. The bin `read` with no wait is excluded (`ignore_bins`) because it is reachable only with read latency 0.

### Exit criteria

| Criterion | Status |
|-----------|--------|
| T01 to T06 pass with 0 errors; T02 passes with many seeds | Passed |
| No assertion A01 to A06 fires; A07 and A08 clean | Passed |
| Functional coverage met, unreachable bins documented | Passed |
| Mutations M01 to M11 detected | Passed (11/11, one seed) |
| No open RTL/spec differences | Passed |
| ISSUE-A01 closed or documented by T07 | Documented by T07 |

## 4. Testbench architecture

```
 +------------------------------ apb2csb_env ------------------------------+
 |                                                                          |
 |  APB agent                                          CSB agent            |
 |  sequencer -> driver --+                  +-- responder (fake NVDLA)     |
 |                        |                  |   ready_pct, rd latency    |
 |                        v                  v                            |
 |                  +-----------  DUT  -----------+                         |
 |                  |   NV_NVDLA_apb2csb (via     |                         |
 |                  |   apb2csb_if + SVA A01-A08) |                         |
 |                  +-----------------------------+                         |
 |                        |                  |                              |
 |                  apb_monitor          csb_monitor                        |
 |                        +--------+---------+                              |
 |                                 v                                        |
 |                 scoreboard (C01-C10, reference model)                    |
 |                 coverage (cg_xfer, cg_reset)                             |
 +--------------------------------------------------------------------------+
```

| Component | Role |
|-----------|------|
| APB agent | Drives SETUP then ACCESS from `apb_item`, waits for `pready`; the monitor rebuilds each transfer and classifies resets |
| CSB agent (responder) | Acts as NVDLA: random `ready`, stores writes, returns read data after a configurable latency; the monitor rebuilds each accepted request |
| Reference model | Predicts the CSB request and read data from each APB item and the spec, not from the RTL |
| Scoreboard | Pairs APB transfers with CSB requests in order and runs C01 to C10 |
| SVA | Cycle-accurate pin checks (A01 to A08) with pass counters (`[SVAR]` lines) |
| Coverage | Functional coverage with named-bin reports (`[COVP]`, `[COVM]`) |
| Watchdog | Fails the test if `pready` does not arrive in time (catches the hang of ISSUE-A01) |

Design decision: expected values come from the APB side and the spec model, never from the CSB monitor, so a DUT bug cannot leak into the expected value.

## 5. Repository layout

```
.
├── README.md
├── docs/
│   ├── spec_apb2csb_en.md                 specification
│   ├── verification_plan_apb2csb.md       verification plan
│   ├── Verification_Report_NV_NVDLA_apb2csb.pdf
│   └── Report_testbench_UVM.*             description of every testbench file
├── rtl/
│   └── NV_NVDLA_apb2csb.v                 original NVDLA RTL
└── tb/                                    all testbench files (flat, for EDA Playground)
    ├── design.sv                          the RTL file used by the simulator
    ├── testbench.sv                       top module tb_top, mutation layer, run_test()
    ├── apb2csb_defs.svh                   shared macro
    ├── apb2csb_if.sv                      interface, clocking blocks, assertions A01-A08, counters
    ├── apb2csb_pkg.sv                     package, includes the classes in order
    ├── apb2csb_cfg.sv                     knobs: ready_pct, rd_lat_min/max, watchdog
    ├── apb_item.sv, csb_item.sv           transaction classes
    ├── apb_driver.sv, apb_monitor.sv, apb_agent.sv
    ├── csb_responder.sv, csb_monitor.sv, csb_agent.sv
    ├── apb2csb_scoreboard.sv              checks C01-C10
    ├── apb2csb_coverage.sv                cg_xfer, cg_reset
    ├── apb2csb_env.sv
    ├── apb2csb_seqs.sv
    ├── apb2csb_tests.sv                   tests T01-T07, ALL, ALL big, rand_reset
    └── run.bash                           regression script
```

On EDA Playground the files must sit in one flat folder. `design.sv` and `testbench.sv` are the two compiled files; the rest are found through `include`.

## 6. How to run

### EDA Playground

1. Create a project: language SystemVerilog/Verilog, methodology UVM 1.2, simulator Xcelium 25.03. Upload every file of `tb/`. `design.sv` holds the original `NV_NVDLA_apb2csb.v`.
2. Tick **Use run.bash shell script** and paste `run.bash` in the run script box.
3. Edit the three config lines at the top and press Run:

```bash
STAGE=directed     # directed | rand | slow | rand_reset | all_big | mutation
SEED_FROM=4
SEED_TO=13
```

| Stage | What it runs |
|-------|--------------|
| `directed` | T01, T03, T04, T05, `ALL`, T07 |
| `rand` | `apb2csb_rand_test`, seeds `SEED_FROM` to `SEED_TO` |
| `slow` | `apb2csb_slow_test`, same seeds |
| `rand_reset` | `apb2csb_rand_reset_test`, same seeds |
| `all_big` | `apb2csb_all_big_test`, same seeds |
| `mutation` | Baseline plus M01 to M11 on `apb2csb_all_test`, KILLED/SURVIVED table |

Use one stage per run to stay under the runtime limit. If the new `STAGE` does not take effect (the log shows a default xrun run), EDA Playground is serving a cached copy: hard refresh, or save the project as a new one.

`run.bash` compiles once (`xrun -elaborate`), then runs each test with `xrun -R` using `-covtest`, `-svseed`, `+UVM_TESTNAME` and `+UVM_MAX_QUIT_COUNT=10,NO`, and prints a summary table (tests, runs, pass, fail, coverage).

### Single test

```
xrun -R -uvm -uvmhome CDNS-1.2 +UVM_TESTNAME=apb2csb_basic_test
```

Pass means `TEST PASSED` in the log, 0 `UVM_ERROR`, and the `SCB` line shows `pairs=2` for T01.

### Mutation runs

DUT outputs pass through `d_*` wires in `tb_top` and are changed before reaching the interface. No plusarg means pass-through.

| Plusarg | Meaning |
|---------|---------|
| `+APB2CSB_MUT=<1..11>` | Activate mutation M01 to M11 |
| `+SVA_OFF` | `sva_err()` only counts: scoreboard-only run |
| `+SCB_OFF` | Scoreboard `err()` returns silently: SVA-only run (watchdog C10 stays on) |

In `run.bash` set `EXTRA="+SVA_OFF"` or `EXTRA="+SCB_OFF"` before `STAGE=mutation`. The default is `EXTRA=""`.

## 7. Results

### Tests and coverage

| Stage / test | Seeds | Runs | Pass | Fail | `cg_xfer` % (min/avg/max) | `cg_reset` % |
|--------------|-------|------|------|------|---------------------------|--------------|
| basic (T01) | fixed | 1 | 1 | 0 | 45.7 | 0 |
| corner (T03) | fixed | 1 | 1 | 0 | 88.3 | 0 |
| reset (T04) | fixed | 1 | 1 | 0 | 51.0 | 75.0 |
| b2b_fast (T05) | fixed | 1 | 1 | 0 | 47.3 | 0 |
| ALL | default | 1 | 1 | 0 | 100.0 | 100.0 |
| rand (T02) | 4 to 13 | 10 | 10 | 0 | 86.0 / 91.0 / 94.7 | 0 |
| rand_reset (T04b) | 14 to 23 | 10 | 10 | 0 | 91.3 / 92.7 / 96.7 | 100 (each seed) |
| slow (T06) | 10 seeds | 10 | 10 | 0 | 84.3 / 87.8 / 91.3 | 0 |
| all_big (ALL x10) | 1 to 10 | 10 | 10 | 0 | 100 / 100 / 100 | 100 / 100 / 100 |
| lat0 (T07) | default | 1 | observation | | | |

`all_big` ran seeds 1 to 10: 60,422 completed transactions in total (30,124 writes, 30,298 reads), 6,021 to 6,067 per seed (average 6,042), 203 resets per seed.

The unified 100% comes from `ALL` and `all_big`, which run all tests in one simulation. Single tests give less (for example `reset` reaches 75% on `cg_reset` because it lacks a reset in the SETUP cycle). There is no IMC on EDA Playground, so coverage of separate runs cannot be merged.

Two bins were adjusted during coverage closure: `cp_lo.nonzero` (address bits `[1:0]` non-zero) needed a looser `c_off` constraint (15% offset); `x_dir_wait.read/none` is unreachable at latency 1 or more and is excluded.

### SVA

From `all_big` seed 4 (36,175 cycles, 6,049 transactions, 203 resets). "Pass" counts only passes with a real antecedent.

| Assertion | Real passes |
|-----------|-------------|
| A01 `a01_fields` | 10,315 |
| A02 `a02_valid_in_access` | 10,315 |
| A03 `a03_posted` | 35,766 |
| A04 `a04_no_reissue` | 12,300 |
| A05 `a05_pready_wr` / `a05_pready_rd` | 5,077 / 17,538 |
| A06 `a06_idle` / `a06_first_read` / `a06_no_x` | 6,992 / 397 / 35,766 |
| A07 `a07_lat_ge1` | 3,034 |
| A08 `a08_rsp_only_if_pending` | 3,009 |

The numbers were cross-checked against independent counters: A03 and `a06_no_x` equal the released-reset cycles (36,175 minus 409 reset cycles); A08 equals the scoreboard read count (3,009); `c_write_wait` = 5,077 minus 3,040 completed writes; read ACCESS cycles 17,538 split exactly into 3,009 completions, 5,238 `valid` cycles and 9,291 `c_read_wait`; `a06_first_read` = 397 matches an independent interface counter (145 accepted plus 252 waiting).

### Mutation

Faults are injected in `tb_top` on the DUT outputs; test `ALL`, one seed. Baseline PASS, 11/11 killed.

| ID | Injected fault | Scoreboard only (`+SVA_OFF`) | SVA only (`+SCB_OFF`) |
|----|----------------|------------------------------|-----------------------|
| M01 | `addr = paddr[16:1]` | killed (C01) | killed (A01) |
| M02 | `nposted = 1` | killed (C01) | killed (A03) |
| M03 | `write` inverted | killed (C01 to C05, C07, C10) | killed (A01, C10) |
| M04 | two `wdat` bits swapped | killed (C02, C04) | survived |
| M05 | `addr[0]` xor `paddr[18]` | killed (C01, C04) | killed (A01) |
| M06 | `valid` ignores the wait flag | killed (C01, C02, C03, C05, C07) | killed (A04, A07, RESP) |
| M07 | flag never cleared | killed (C10) | killed (C10) |
| M08 | `valid` rises in SETUP | killed (C01, C02, C05, C07) | killed (A02, A04, A07) |
| M09 | write `pready` forced to 1 | killed (C01, C02, C04, C07) | killed (A05) |
| M10 | flag not cleared by reset | killed (C10) | killed (A06) |
| M11 | `prdata` one cycle late | killed (C03, C04) | survived |

- Scoreboard alone catches 11/11; SVA alone catches 9/11 and misses the two data faults M04 and M11, because SVA does not check data. No fault is caught by SVA alone.
- C10 is a watchdog that stays on in the SVA-only runs, so M03 and M07 there are helped by C10.
- M06, M07 and M10 are emulations at the output with a shadow flag `low_m`, not RTL edits.

## 8. Known issues and limitations

### Known issues

| ID | Issue | Status |
|----|-------|--------|
| ISSUE-A01 | If NVDLA returned read data in the request cycle (latency 0), the flag would be set at that edge and never cleared, so the next read hangs. T07 prints `HANG observed`. A07 and the standard tests assume latency of at least 1. | Open: documented, unconfirmed against the real NVDLA, whose documentation gives no latency |
| ISSUE-A02 | `nvdla2csb_valid` with no read pending is a protocol violation of the NVDLA side, not a DUT defect. The responder never does it (A08 never fires). | Open: environment assumption, no DUT test |
| ISSUE-A03 | No `pslverr`. NVDLA does not report CSB errors and reads from unmapped space return 0. | Closed, by design; tie-off is an integration matter |

### Limitations

1. **Mutation is testbench-level only.** Faults M01 to M11 are injected at the DUT outputs, not in the RTL; M06, M07 and M10 are emulations; one test and one seed. The effect on the conclusion is small because the DUT has one state flag and mostly combinational logic.
2. **Read latency and register map not checked on the real design.** The latency has not been measured with the real `csb_master`; some addresses in T03 (RUBIK and a few units) may not exist in nv_small. This does not change the DUT verdict, since the module only slices address bits.
3. **Coverage cannot be merged between runs** (no IMC on EDA Playground).
4. No faults were injected into the CSB responder besides M04 and M11.

### Optional follow-ups

- Measure the real read latency with `csb_master` and close ISSUE-A01.
- Add `ifdef` mutations to the RTL itself and rerun M01 to M11 on more seeds.
- Add faults outside the plan (for example `paddr[17]` stuck, `nposted` wrong only on reads, write `pready` one cycle late).
- Add a data check on the SVA side if SVA should be independent of the scoreboard.
- Recheck the nv_small register map used by T03.

## 9. Documents and references

| Document | Content |
|----------|---------|
| `docs/spec_apb2csb_en.md` | Specification: interface, timing, requirements R01 to R10, issues |
| `docs/verification_plan_apb2csb.md` | Plan: architecture, tests, checks, assertions, coverage, mutation plan, exit criteria |
| `docs/Verification_Report_NV_NVDLA_apb2csb.pdf` | Results report: coverage, SVA cross-checks, mutation analysis |
| Report testbench UVM | Description of every testbench file |

External: NVDLA open-source hardware documentation (CSB interface and register map).
