# APB2CSB Verification Plan

**DUT:** `NV_NVDLA_apb2csb`  |  **Spec:** `spec_apb2csb_en.md` v1.0  |  **RTL:** `NV_NVDLA_apb2csb.v` (as provided by the team)  |  **Status:** closed 2026-11-20 (see section 11)  |  **Methodology:** UVM (constrained random + directed), SVA, functional coverage

## 1. Scope

**In scope:** requirements R01 to R04 and R06 to R09 of the spec (one CSB request per APB transfer, field mapping, write data, read data, no re-issue of a pending read, valid only in ACCESS, `pready`, reset).

**System level only:** R05 (read back of a written value) is a property of the fake CSB slave plus the DUT pass-through; it is checked by the scoreboard model but is not a DUT-internal requirement.

**Assumption to confirm:** R10 (read latency >= 1). Covered by assertion A07 and optional test T07; the real latency is measured with `csb_master` in simulation.

**Out of scope:** `csb_master` and every block behind it (replaced by a fake CSB slave); the Vivado AXI APB Bridge in front (replaced by an APB agent); `pslverr` (the module has no such port, ISSUE-A03).

## 2. Testbench Architecture

| Component | Role |
|-----------|------|
| APB agent (master, active) | Driver + sequencer apply `apb_item` (address, data, direction, idle gap before the transfer) as SETUP then ACCESS, and wait for `pready`. Monitor rebuilds each transfer and counts wait cycles. |
| CSB agent (slave, active) | Responder acting as NVDLA: drives `csb2nvdla_ready` randomly per `cfg.ready_pct`, stores writes in `mem[]`, returns read data after `rd_lat_min` to `rd_lat_max` cycles through `nvdla2csb_valid` / `nvdla2csb_data`. Unwritten cells return a value derived from the address. Monitor rebuilds each accepted CSB request. |
| Reference model | From each `apb_item`: expected CSB `write`, `addr` = `paddr[17:2]`, `wdat`, `nposted` = 0; keeps `model[]` keyed by `addr[17:2]` to predict read data (R05). Written from the spec, not from the RTL. |
| Scoreboard | Two FIFOs pair each APB transfer with the next accepted CSB request in order and compare (section 4). Checks `prdata` against the model and at end of test that the counts match. |
| SVA (interface-level) | Cycle-accurate checks on pins (section 5). |
| Coverage collector | `apb2csb_coverage` (subscriber of both monitors): functional coverage sampled from the pins (section 6). Prints the unhit cross bins by name. |
| Watchdog | Fails the test if `pready` does not arrive within `rd_lat_max` plus the maximum ready delay plus margin after ACCESS starts (catches the hang of ISSUE-A01). |

### 2.1 Design Decisions and Limitations

**DD-A01: Expected values come from the APB side and the spec model, not from the CSB monitor.**
The scoreboard predicts the CSB request from the APB item and compares it with what the CSB monitor saw. A bug in the DUT cannot leak into the expected value.

- **Limitation:** the CSB monitor and the DUT share the same `pclk` view of the interface; a handshake misunderstanding shared by both would go unnoticed. The assertions in section 5 are written from the APB and CSB protocols, independently of the RTL, to reduce this risk.

**DD-A02: The fake CSB responder is zero-delay free.**
Standard tests keep `rd_lat_min` >= 1 because R10 is an open assumption. Latency 0 is driven only by optional T07, because it breaks the DUT by construction (ISSUE-A01) and would hide other failures if used in regression.

- **Limitation:** until L is measured with the real `csb_master`, the latency ranges in T02, T03 and T06 are proposals.

## 3. Test List

Test classes: `apb2csb_basic_test` (T01); `apb2csb_rand_test` (T02); `apb2csb_corner_test` (T03); `apb2csb_reset_test` (T04); `apb2csb_b2b_fast_test` (T05); `apb2csb_slow_test` (T06); `apb2csb_lat0_test` (T07, optional). A test is selected with `+UVM_TESTNAME=<name>`. Further classes: `apb2csb_all_test` (ALL), `apb2csb_all_big_test` (ALL x10) and `apb2csb_rand_reset_test` (T04b, random resets).

| Test ID | Name            | Type               | Description                                                                                                                                                                                                                                                                                                                                                                   | Requirements           |
| ------- | --------------- | ------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------- |
| T01     | basic (smoke)   | Directed           | Idle 2 cycles, write `0x5010` = `0x1234_5678`, idle 2 cycles, read `0x5010`. Responder: `ready` always 1, read latency 1. Expected: 2 APB-CSB pairs match, CSB `addr` = `0x1404`, `prdata` = `0x1234_5678`, 0 `UVM_ERROR`.                                                                                                                                                    | R01 to R04, R07, R08   |
| T02     | random          | Constrained random | 300 random commands: 4-byte aligned addresses, 60% in the first 32 registers, 60% back-to-back, data often `0` and `0xFFFF_FFFF`, upper bits `[31:18]` random. Responder: `ready` 70%, read latency 1 to 4. Run with many seeds.                                                                                                                                              | R01 to R04, R06 to R08 |
| T03     | corner          | Directed           | Write then read 8 addresses (`0x0004`, `0x2000`, `0x5010`, `0x7004`, `0xB048`, `0xD00C`, `0x10000`, `0x3FFFC`); write and read `0` and `0xFFFF_FFFF`; read the unwritten cell `0x3F00`; read `0xFFFC_0004` (must alias to `0x0004`); 20 write-read pairs back-to-back (62 commands). Responder: `ready` 20%, read latency 1 to 12.                                            | R01 to R06, R08        |
| T04     | reset           | Directed           | Reset when idle, in the middle of a write ACCESS (`ready` = 0), and while waiting for read data; rerun the T01 scenario after each. Responder: `ready` 20%, read latency 8 to 12. Expected: after reset (APB idle) `csb2nvdla_valid` = 0 and `pready` = 1; the first read after reset still issues a request and completes; the scoreboard dropped the interrupted transfers. | R09                    |
| T05     | b2b_fast        | Directed           | 100 write-read pairs with no idle cycles. Responder: `ready` 100%, read latency 1. No request lost or duplicated at full speed.                                                                                                                                                                                                                                               | R01, R05, R06          |
| T06     | slow            | Constrained random | 50 random commands with a very slow NVDLA: `ready` 20%, read latency 20 to 30. Assertion A04 holds, no hang.                                                                                                                                                                                                                                                                  | R01, R06, R08          |
| T07     | lat0 (optional) | Directed           | Read with latency 0 to document the hang of ISSUE-A01. Characterization only; not part of regression and not counted in exit criteria if R10 holds.                                                                                                                                                                                                                           | R10                    |

**Optional additional tests** (not implemented; not part of the exit criteria; the project is closed without them). They target the wait flag `rd_trans_low`, the only state of the module (R06). T05 does not cover read-read, because its sequence alternates write and read.

| ID | Name | Type | Scenario | Requirements |
|----|------|------|----------|--------------|
| O1 | rd_rd_b2b | Directed | 20 reads back to back (gap 0), same and different addresses. Responder: `ready` 70%, read latency 1 to 4. The flag is set and cleared correctly between consecutive reads; no request lost or duplicated. | R01, R06 |
| O2 | rd_wr_b2b | Directed | Read followed immediately by a write, read latency 8 to 12. The write is not blocked by the flag and ends at its first `ready` cycle. | R06, R08 |
| O3 | overwrite | Directed | Write address A twice with different values, then read A: the last value wins. Checks the scoreboard model and the responder rather than the DUT. | R05 |
| O4 | prev_dir cross | Coverage | Add a cross of the previous transfer direction and the current direction (read-read, read-write, write-read, write-write) to `cg_xfer`, so that read-read and read-write are shown to be hit. | R06 |

## 4. Checks

| Check ID | Type | Description | Requirements |
|----------|------|-------------|--------------|
| C01 | Scoreboard | For each accepted CSB request: `write` = `pwrite`, `addr` = `paddr[17:2]` of the paired APB transfer, `nposted` = 0. | R02 |
| C02 | Scoreboard | For each write: `csb2nvdla_wdat` = `pwdata`. | R03 |
| C03 | Scoreboard | For each read: `prdata` in the `pready` cycle equals the data the responder returned (`nvdla2csb_data` in the `nvdla2csb_valid` cycle). | R04 |
| C04 | Scoreboard | Read back: a read of a location written earlier returns the model value; a read of an unwritten cell returns the address-derived value; `0xFFFC_0004` returns the value written at `0x0004`. | R02, R05 |
| C05 | Scoreboard | Every completed APB transfer pairs with exactly one accepted CSB request, in order; no request without a transfer, no transfer without a request. | R01 |
| C06 | Scoreboard | While waiting for read data (request accepted, no `nvdla2csb_valid` yet) no second request is accepted. That a write is not blocked by the flag is exercised only by optional O2. | R06 |
| C07 | Scoreboard | A write's `pready` equals `csb2nvdla_ready` in the same cycle (w = 0 when `ready` is already 1 in cycle 0); a read's `pready` equals `nvdla2csb_valid`. | R08 |
| C08 | Scoreboard | After reset: `csb2nvdla_valid` = 0 and `pready` = 1 with APB idle; transfers interrupted by reset produce no scoreboard entry; the next transfer is correct. | R09 |
| C09 | Scoreboard | End of test: number of APB transfers equals the number of accepted CSB requests; no unfinished transaction left. | R01 |
| C10 | Watchdog | `pready` arrives within `rd_lat_max` + maximum ready delay + margin after ACCESS starts. | R06, R10 |

## 5. SVA Assertions (interface-level, pins only)

The scoreboard is the primary checker. SVA reports the exact failing cycle. All are disabled while `prstn` is low.

| ID  | Property                                                                                                                                                                                                                                                                               | Requirements | Priority |
| --- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------ | -------- |
| A01 | When `csb2nvdla_valid` = 1: `csb2nvdla_write` = `pwrite` and `csb2nvdla_addr` = `paddr[17:2]`.                                                                                                                                                                                         | R02          | Baseline |
| A02 | `csb2nvdla_valid` = 1 only when `psel` and `penable` are both 1.                                                                                                                                                                                                                       | R07          | Baseline |
| A03 | `csb2nvdla_nposted` is always 0.                                                                                                                                                                                                                                                       | R02          | Baseline |
| A04 | While `pwrite` = 0 and read data is pending (request accepted, no `nvdla2csb_valid` yet), `csb2nvdla_valid` = 0.                                                                                                                                                                       | R06          | Baseline |
| A05 | In ACCESS: write implies `pready` = `csb2nvdla_ready`; read implies `pready` = `nvdla2csb_valid`.                                                                                                                                                                                      | R08          | Baseline |
| A06 | When `psel` = 0: `csb2nvdla_valid` = 0 and `pready` = 1; after reset release the first read issues a request; no X on outputs.                                                                                                                                                         | R09          | Baseline |
| A07 | `nvdla2csb_valid` does not rise in the same cycle the read request is accepted. Checks the NVDLA-side model, not the DUT.                                                                                                                                                              | R10          | Baseline |
| A08 | `nvdla2csb_valid` never rises when no read is pending. Checks the responder, not the DUT.                                                                                                                                                                                              | ISSUE-A02    | Baseline |
| A09 | Every cycle, with or without `valid`: `csb2nvdla_write` = `pwrite`, `csb2nvdla_addr` = `paddr[17:2]`, `csb2nvdla_wdat` = `pwdata`. A01 and C01/C02 check these only while `valid` = 1; spec R02, R03 and 3.2 require them every cycle. Not implemented; not part of the exit criteria. | R02, R03     | Optional |

```systemverilog
// A02
a02_valid_in_access: assert property (@(posedge pclk) disable iff (!prstn)
  csb2nvdla_valid |-> (psel && penable))
  else `uvm_error("SVA", "csb2nvdla_valid outside APB ACCESS")
// A01
a01_fields: assert property (@(posedge pclk) disable iff (!prstn)
  csb2nvdla_valid |-> (csb2nvdla_write == pwrite && csb2nvdla_addr == paddr[17:2]))
  else `uvm_error("SVA", "CSB request fields do not follow APB")
```

## 6. Functional Coverage

| Covergroup | Coverpoints / crosses                                                                                                     |
| ---------- | ------------------------------------------------------------------------------------------------------------------------- |
| cg_dir     | Read, write.                                                                                                              |
| cg_unit    | Target unit by address range: GLB `0x0000`, MCIF `0x2000`, CDMA `0x5000`, CMAC `0x7000`, SDP `0xB000`, PDP `0xD000`.      |
| cg_page    | Start, middle, end of the 256 KB space; upper bits `[31:18]` equal to 0 and not 0; low bits `[1:0]` equal to 0 and not 0. |
| cg_wait    | `pready` wait cycles: 0, 1 to 7, 8 or more.                                                                               |
| cg_gap     | Idle gap between APB transfers: 0 (back-to-back), 1 to 3, larger.                                                         |
| cg_data    | `0`, `0xFFFF_FFFF`, other.                                                                                                |
| cg_reset   | Reset when idle, in the middle of a write, while waiting for read data.                                                   |
| cg_cross   | `cg_dir` x `cg_wait`; `cg_dir` x `cg_gap`.                                                                                |

**Targets:** 100% on the covergroups above, excluding documented unreachable bins. One bin is excluded: `read` with no wait (`x_dir_wait`), reachable only at read latency 0 (ISSUE-A01).

**Implementation note:** the covergroups above are implemented as coverpoints of `cg_xfer` (`dir`, `unit`, `page`, `hi`, `lo`, `wait`, `gap`, `data`, crosses `x_wait`, `x_gap`) and `cg_reset` (reset when idle, in write, in read, in SETUP).

## 7. Requirement Traceability

| Requirement | Tests | Checks / Assertions | Coverage |
|-------------|-------|---------------------|----------|
| R01 | T01 to T03, T05, T06 | C05, C09 | cg_wait, cg_cross |
| R02 | T01 to T03 | C01, C04, A01, A03, A09 (optional) | cg_page, cg_unit |
| R03 | T01 to T03 | C02, A09 (optional) | cg_data |
| R04 | T01 to T03 | C03 | cg_wait |
| R05 | T01, T03, T05 (directed), T02 (random) | C04 | cg_gap, cg_cross |
| R06 | T02, T03, T06 | C06, C10, A04 | cg_wait (long bin) |
| R07 | T01 to T03 | A02 | none |
| R08 | T02, T03 | C07, A05 | cg_wait |
| R09 | T04 | C08, A06 | cg_reset |
| R10 | T02, T03, T07 (optional) | A07, C10 | cg_wait |

## 8. Mutation Plan (testbench effectiveness)

One fault per build, selected by a define (`ifdef` hooks in `NV_NVDLA_apb2csb`); each mutant must be caught by at least one check or assertion. Faults are injected at the testbench level (`tb_top`, selected by `+APB2CSB_MUT=<n>`); the RTL is not modified.

| ID | Injected fault | Expected detector |
|----|----------------|-------------------|
| M01 | `csb2nvdla_addr` = `paddr[16:1]` (off by one bit) | C01, A01 (T01, T02) |
| M02 | `csb2nvdla_nposted` = 1 | A03, C01 |
| M03 | `csb2nvdla_write` inverted | C01, A01 |
| M04 | Two `pwdata` bits swapped in `csb2nvdla_wdat` | C02 (T03) |
| M05 | `csb2nvdla_addr` also uses `paddr[18]` | C01 (T03, upper bits `[31:18]` non-zero) |
| M06 | `rd_trans_low` never set (read request re-issued while waiting) | A04, C06 (T03, T06) |
| M07 | `rd_trans_low` never cleared (second read hangs) | C10, C05 (T02) |
| M08 | `csb2nvdla_valid` ignores `penable` (valid in SETUP) | A02 |
| M09 | Write `pready` ignores `csb2nvdla_ready` (always 1) | A05, C07 (T03, `ready` 20%) |
| M10 | Reset does not clear `rd_trans_low` | C08, A06 (T04) |
| M11 | `prdata` registered (one cycle late) | C03 |

Implementation: the DUT outputs go to `d_*` wires and are mutated in `tb_top` before reaching the interface (no plusarg = outputs pass through unchanged). M06, M07 and M10 are port-level emulations using a shadow flag `low_m`, not RTL edits. `run.bash` compiles once, runs `all_test` per mutant (`STAGE=mutation`) and prints a KILLED/SURVIVED/INVALID table. A mutant is killed by any check error, UVM error or assertion failure.

**Result (all_test, one seed):** baseline PASS; 11/11 KILLED, 0 INVALID.

| ID | First-firing checks |
|----|---------------------|
| M01 | A01, C01 |
| M02 | A03 |
| M03 | A01, C01, C10 |
| M04 | C02, C04 |
| M05 | A01 |
| M06 | A04, A07, C01, C02, C05, C07 |
| M07 | C10 (watchdog only) |
| M08 | A02, A04, A07, C01, C05, C07 |
| M09 | A05, C01, C02, C04, C07 |
| M10 | A06 (SVA only) |
| M11 | C03, C04 |

Caveats: the list shows only checks that fired before `+UVM_MAX_QUIT_COUNT=10` stopped the run; M07 is caught only by the C10 watchdog; M06, M07 and M10 are emulations; the faults were chosen by the author together with the checks; A07 and A08 are environment checks; one test and one seed only. Independent attribution (same test and seed): scoreboard only (`+SVA_OFF`) kills 11/11; SVA only (`+SCB_OFF`) kills 9/11 and misses M04 and M11 (data faults, which SVA does not check). No fault is caught by SVA alone. M10 is caught by C10 as well as A06. Optional follow-ups: faults outside this list, more seeds.

## 9. Exit Criteria

| Criterion | Status |
|-----------|--------|
| T01 to T06 pass with 0 `UVM_ERROR` and 0 `UVM_FATAL`; the scoreboard checked at least one transaction (no false PASS); T02 passes with many seeds (for example 10) | Passed (T01 to T06 in `ALL`; `rand` seeds 4 to 13, `rand_reset` seeds 14 to 23, `all_big` seeds 1 to 10: all PASS, 0 errors) |
| No assertion A01 to A06 fires in any run; A07 and A08 are clean for the chosen responder configuration | Passed (0 SVA failures; every assertion has non-vacuous passes) |
| Functional coverage target met; unreachable bins documented | Passed (`cg_xfer` 100%, `cg_reset` 100% in `ALL` and `all_big`; `read/no-wait` bin excluded, reachable only with latency 0) |
| Mutations M01 to M11 detected | Passed (11/11 killed, one seed; see caveats in section 8) |
| Every RTL/spec difference recorded and sent to the designer; no open defects | Passed (no RTL/spec difference found) |
| ISSUE-A01 closed: read latency measured with `csb_master`, or the hang documented by T07 | Documented by T07 (`HANG observed`); real latency not measured (optional) |

## 10. Bring-up Phases

| Phase | Scope | Notes | Status |
|-------|-------|-------|--------|
| 1 | T01 | Compile the environment, confirm `pready` timing and the pairing of APB and CSB items with a single write-read pair. | Done |
| 2 | T02, T05 | Random and full-speed traffic; scoreboard and A01 to A05 bring-up. | Done |
| 3 | T03, T04, T06 | Corner addresses and aliasing, reset, very slow NVDLA. | Done (T06 inside `ALL`; standalone `slow` stage: 10 seeds, all PASS, `cg_xfer` 84.3 / 87.8 / 91.3) |
| 4 | Coverage, mutation | Coverage closure and mutation runs M01 to M11. | Done (coverage 100%/100%, 11/11 killed); independent attribution done: scoreboard 11/11, SVA 9/11 |
| 5 | T07 (optional) | Latency 0 characterization; measure the real latency with `csb_master`. | T07 done; real latency measurement optional |

## 11. Status

| Item | Status |
|------|--------|
| Plan reviewed against spec v1.0 and the RTL as provided | Done |
| Environment | EDA Playground, Xcelium 25.03, UVM 1.2; compiled and run with `run.bash` |
| T01 to T06 | Passed (see exit criteria) |
| T07 | Run: `HANG observed` at read latency 0 (characterization) |
| Assertions | 0 failures; counts cross-checked against other counters |
| Functional coverage | `cg_xfer` 100%, `cg_reset` 100% (single run `ALL` / `all_big`; no IMC merge) |
| Regression volume | `all_big`: seeds 1 to 10, 60,422 completed transactions (6,021 to 6,067 per seed); `rand` 10 seeds, `rand_reset` 10 seeds, `slow` 10 seeds |
| Mutation runs | 11/11 killed, baseline PASS (all_test, one seed) |
| RTL used | Original RTL for all runs (confirmed by the team) |
| RTL bugs | None found; risk ISSUE-A01 (read latency 0) documented, unconfirmed against real NVDLA |
| Closed | Verification of `NV_NVDLA_apb2csb` closed on 2026-11-20 on these results; remaining risk: ISSUE-A01 (real read latency not measured) |
| Optional follow-ups | Optional tests O1 to O4 (read-read and read-write back to back, overwrite, previous-direction cross); optional assertion A09 (pass-through every cycle); faults outside M01 to M11 and more seeds; measure read latency with `csb_master` (ISSUE-A01); recheck the nv_small register map used by T03 |
