# APB2CSB Specification

**Module:** `NV_NVDLA_apb2csb`
**Version:** 1.0
**Status:** Reconciled with the RTL `NV_NVDLA_apb2csb.v` as provided by the team (see `verification_plan_apb2csb.md`). Read-latency assumption R10 is open.
**Revision note:** v1.0 is the first complete version. Requirements R01 to R07 come from the team's verification guide (Block 1); R08 to R10 were added to cover the handshake, reset and the read-latency assumption, then checked against the RTL. Issue IDs are kept stable so that test references stay valid.

## 1. Overview

`NV_NVDLA_apb2csb` converts an APB transfer into a CSB request and returns CSB read data to the APB master. It is the only path the CPU uses to configure NVDLA. The module is an APB slave toward the CPU and a CSB master toward `csb_master` in the NVDLA core. Both sides run on one clock (`pclk`). The APB address is a byte address; the CSB address is a 16-bit word address (`paddr[17:2]`), giving a 256 KB register space. Writes are posted (`csb2nvdla_nposted` = 0). The only internal state is one flag, `rd_trans_low`, meaning "a read request was accepted and its data has not returned yet". The module has no `pslverr`: NVDLA does not report CSB errors, and reads from unmapped space return 0.

## 2. Interface

![Pin diagram of NV_NVDLA_apb2csb](apb2csb_block.png)

*Figure 1. Pin diagram of `NV_NVDLA_apb2csb` (arrows show signal direction).*

| Signal              | Direction | Width | Description |
|---------------------|-----------|-------|-------------|
| `pclk`              | input     | 1     | Clock shared by the APB and CSB sides. |
| `prstn`             | input     | 1     | Asynchronous reset, active low. |
| `psel`              | input     | 1     | APB select. |
| `penable`           | input     | 1     | APB access phase. |
| `pwrite`            | input     | 1     | 1: write. 0: read. |
| `paddr`             | input     | 32    | APB byte address. Only bits `[17:2]` are used. |
| `pwdata`            | input     | 32    | APB write data. |
| `prdata`            | output    | 32    | APB read data. Wired from `nvdla2csb_data`; meaningful in the `pready` cycle of a read. |
| `pready`            | output    | 1     | APB ready. 0 makes the master wait. |
| `csb2nvdla_valid`   | output    | 1     | CSB request valid. |
| `csb2nvdla_ready`   | input     | 1     | NVDLA accepts the request. |
| `csb2nvdla_addr`    | output    | 16    | Word address, `paddr[17:2]`. |
| `csb2nvdla_wdat`    | output    | 32    | Write data, `pwdata`. |
| `csb2nvdla_write`   | output    | 1     | 1: write. 0: read. Follows `pwrite`. |
| `csb2nvdla_nposted` | output    | 1     | Always 0 (posted write). |
| `nvdla2csb_valid`   | input     | 1     | Read data valid, a one-cycle pulse. No back-pressure. |
| `nvdla2csb_data`    | input     | 32    | Read data. |

### 2.1 Address mapping

`csb2nvdla_addr` takes only `paddr[17:2]`. Bits `[1:0]` (word alignment) and `[31:18]` are ignored, so addresses that differ only in those bits map to the same CSB address (aliasing, by design).

| `paddr` (byte) | `csb2nvdla_addr` (word) | Note |
|----------------|-------------------------|------|
| `0x0000_0004`  | `0x0001` | GLB `INTR_MASK` |
| `0x0000_5010`  | `0x1404` | CDMA register |
| `0x0003_FFFC`  | `0xFFFF` | Last address of the 256 KB space |
| `0xFFFC_0004`  | `0x0001` | Extra upper bits: must alias to `0x0004` |

NVDLA v1 register map (byte offsets in the 256 KB space; the NVDLA hardware spec marks it "not final"): GLB `0x0000`, MCIF `0x2000`, SRAMIF `0x3000`, BDMA `0x4000`, CDMA `0x5000`, CSC `0x6000`, CMAC_A `0x7000`, CMAC_B `0x8000`, CACC `0x9000`, SDP_RDMA `0xA000`, SDP `0xB000`, PDP_RDMA `0xC000`, PDP `0xD000`, CDP_RDMA `0xE000`, CDP `0xF000`, RUBIK `0x10000`. The nv_small build may omit some units; this does not matter to this module, which only slices address bits.

## 3. Behavior and Timing

An APB transfer has a SETUP phase (`psel` = 1, `penable` = 0) followed by an ACCESS phase (`psel` = 1, `penable` = 1). The module raises a CSB request only in ACCESS and holds `pready` low until the CSB side has finished. `csb2nvdla_valid`, `csb2nvdla_addr`, `csb2nvdla_wdat`, `csb2nvdla_write`, `csb2nvdla_nposted`, `prdata` and `pready` are combinational from the inputs and the wait flag; only `rd_trans_low` is registered.

### 3.0 Terms

| Term | Definition |
|------|------------|
| SETUP cycle | A `pclk` cycle with `psel` = 1 and `penable` = 0. |
| ACCESS cycle | A `pclk` cycle with `psel` = 1 and `penable` = 1. Cycle 0 of a transfer is its first ACCESS cycle. |
| Accepted request | A CSB request is accepted in a cycle where `csb2nvdla_valid` = 1 and `csb2nvdla_ready` = 1 at the same time. Cycles with `valid` = 1 and `ready` = 0 are waiting cycles of the same request, not new requests. Each completed APB transfer has exactly one accepted cycle. |
| Wait cycle | An ACCESS cycle with `pready` = 0. The number of wait cycles of a transfer is its length in ACCESS cycles minus 1. |
| Completed transfer | An APB transfer whose ACCESS phase reaches a cycle with `pready` = 1 (the `pready` cycle). A transfer discarded by reset is not completed. |
| Read latency L | Number of `pclk` cycles from the cycle a read request is accepted to the cycle `nvdla2csb_valid` = 1 (see 3.1). |
| Wait flag | The register `rd_trans_low`: set when a read request is accepted, cleared when `nvdla2csb_valid` = 1. |
| Cycle numbering | Cycles are counted on `pclk`. Signals are sampled at the rising edge of `pclk`. Combinational outputs are evaluated in the same cycle as their inputs. |

### 3.1 Transfer timeline

Cycle 0 is the first ACCESS cycle of a transfer. NVDLA read latency L (see 3.0) is the number of `pclk` cycles from the cycle the read request is accepted to the cycle `nvdla2csb_valid` = 1. R10 requires L >= 1.

| Event | Cycle |
|-------|-------|
| Write: `csb2nvdla_valid` = 1 from the start of ACCESS | 0 |
| Write: accepted and `pready` = 1 (transfer ends) | w = the earliest ACCESS cycle in which `csb2nvdla_ready` = 1 (`csb2nvdla_valid` held until then). w = 0 if `ready` is already 1 in cycle 0: no wait. Each cycle with `ready` = 0 adds one wait cycle, so w equals the number of wait cycles. |
| Read: `csb2nvdla_valid` = 1 from the start of ACCESS (flag clear) | 0 |
| Read: request accepted, flag `rd_trans_low` set at the next edge | a = the earliest ACCESS cycle in which `csb2nvdla_ready` = 1 (a = 0 if `ready` is already 1 in cycle 0) |
| Read: flag set, `csb2nvdla_valid` = 0 while waiting | a + 1 until data returns |
| Read: `nvdla2csb_valid` = 1, `prdata` = `nvdla2csb_data`, `pready` = 1 (transfer ends) | a + L |
| Flag cleared at the next edge | a + L + 1 |
| Idle or SETUP: `csb2nvdla_valid` = 0, `pready` = 1 | any |

"First cycle" in the table means the first of the cycles in which `ready` is 1, counted from cycle 0. It does not mean a fixed delay of one cycle.

Write example, NVDLA busy for 2 cycles and then accepting (here the SETUP cycle is shown as cycle -1; cycle 0 is the first ACCESS cycle):

| Cycle | Phase | `penable` | `csb2nvdla_valid` | `csb2nvdla_ready` | `pready` | Note |
|-------|-------|-----------|-------------------|-------------------|----------|------|
| -1 | SETUP | 0 | 0 | x | 1 | No request yet |
| 0 | ACCESS | 1 | 1 | 0 | 0 | Not accepted, the master waits |
| 1 | ACCESS | 1 | 1 | 0 | 0 | Still waiting, `valid` held |
| 2 | ACCESS | 1 | 1 | 1 | 1 | Accepted, the write ends: w = 2 |

If `ready` = 1 in cycle 0, the write ends in cycle 0 (w = 0) with no wait cycle. A write is posted (`csb2nvdla_nposted` = 0), so the module does not wait for a completion response; acceptance by NVDLA ends the write.

Flag rules: the flag is set when a read request is accepted, cleared when `nvdla2csb_valid` = 1 while the flag is 1, and the clear has priority over the set. A back-to-back read can only start after the previous read's `pready` cycle.

### 3.2 Output summary

Per cycle, with `ACCESS` = `psel` and `penable`:

| Output | Value |
|--------|-------|
| `csb2nvdla_valid` | `ACCESS` and (`pwrite` = 1, or `pwrite` = 0 and wait flag = 0) |
| `csb2nvdla_addr` | `paddr[17:2]`, every cycle |
| `csb2nvdla_wdat` | `pwdata`, every cycle |
| `csb2nvdla_write` | `pwrite`, every cycle |
| `csb2nvdla_nposted` | 0, every cycle |
| `pready` | In ACCESS: `csb2nvdla_ready` for a write, `nvdla2csb_valid` for a read. Otherwise 1. |
| `prdata` | `nvdla2csb_data`, every cycle (meaningful only in the `pready` cycle of a read) |

### 3.3 Assumptions on the environment

These hold for all standard tests. A test that breaks one is a negative or corner test and is named as such.

- The APB master follows the protocol: SETUP, then ACCESS held (`paddr`, `pwrite`, `pwdata` stable) until `pready` = 1; the next transfer starts after the `pready` cycle. There is one transfer at a time.
- `pclk` is the only clock for both sides; there is no clock-domain crossing.
- NVDLA returns exactly one `nvdla2csb_valid` pulse per accepted read, in request order, at least 1 cycle after acceptance (R10), and never without an accepted read (ISSUE-A02). There is no back-pressure on this channel.
- `csb2nvdla_ready` may change in any cycle (it is a random per-cycle value in the testbench).
- Reset (`prstn` = 0) may be applied at any time, including in the middle of a transfer.

## 4. Functional Requirements

| ID  | Requirement | Status |
|-----|-------------|--------|
| R01 | Each completed APB transfer produces exactly one accepted CSB request (see 3.0): none lost, none duplicated. While `csb2nvdla_ready` = 0, `csb2nvdla_valid` is held until `ready` = 1 and still counts as one request. | Defined (RTL matches) |
| R02 | Every CSB request has `csb2nvdla_write` = `pwrite`, `csb2nvdla_addr` = `paddr[17:2]` and `csb2nvdla_nposted` = 0. Bits `[31:18]` and `[1:0]` of `paddr` have no effect. `write` follows `pwrite` every cycle, independent of `valid`. | Defined (RTL matches) |
| R03 | `csb2nvdla_wdat` = `pwdata`, unchanged (including `0x0` and `0xFFFF_FFFF`). | Defined (RTL matches) |
| R04 | Read: `prdata` = `nvdla2csb_data` in the cycle `nvdla2csb_valid` = 1. `prdata` has no meaning outside the `pready` cycle of a read. | Defined (RTL matches) |
| R05 | Reading a location just written returns the written value. This is a system property (the fake CSB slave stores data); the DUT must only pass data through unchanged. | Not a DUT property; checked at system level |
| R06 | An accepted read is not re-issued while waiting for data. The wait flag blocks only reads, not writes (the APB master does not start a write before `pready`). | Defined (RTL clarified) |
| R07 | `csb2nvdla_valid` is high only in the ACCESS phase (`psel` and `penable` both 1). No `valid` in SETUP or idle. | Defined (RTL matches) |
| R08 | `pready` is combinational. Write: `pready` = `csb2nvdla_ready`. Read: `pready` = `nvdla2csb_valid`. Both apply in ACCESS. In idle and SETUP `pready` = 1. | Defined (RTL matches) |
| R09 | Reset is asynchronous (`prstn` low) and clears the wait flag. `csb2nvdla_valid` and `pready` do not depend on reset: with `psel` = 0, `valid` = 0 and `pready` = 1. After reset release the first read issues its request and completes. | Defined (RTL clarified) |
| R10 | NVDLA returns read data at least 1 cycle after the read request is accepted (L >= 1). The official NVDLA hardware spec says the read data channel is valid-only, with no back-pressure, in request order, and gives no latency value. | Assumption, open (ISSUE-A01) |

Examples for R06 and R09:

```
R06  read accepted at cycle a (flag set), next cycle: csb2nvdla_valid = 0 until nvdla2csb_valid = 1
R09  reset while waiting for read data -> flag = 0; after release, psel = 0: valid = 0, pready = 1;
     next read: csb2nvdla_valid = 1 in ACCESS, completes normally
```

## 5. Known Issues

Issues predicted from review of the RTL. Each is to be confirmed or closed by a directed test or an assertion; a confirmed issue gets a bug report.

### ISSUE-A01: Read data in the same cycle as the request (latency 0)

**Status:** open. Depends on R10; the NVDLA documentation gives no latency. Figures received from the team (minimum 1, typical 3 to 5, maximum 6 to 12 cycles, APB read 5 to 15 `pclk`) have no known source and are not used as limits.

If NVDLA returned read data in the same cycle the request is accepted (L = 0), the wait flag would be set at that clock edge with no later `nvdla2csb_valid` to clear it. That read still completes (`pready` = `nvdla2csb_valid` = 1), but the next read cannot raise `csb2nvdla_valid` and hangs waiting for data. For L >= 1 this cannot happen.

- **Expected behavior:** none required of the DUT if R10 holds; the testbench must not drive L = 0 in standard tests.
- **Detection:** assertion A07 on the NVDLA-side model; optional test T07 (`rd_lat` = 0) records the hang. Confirm L by measuring with `csb_master` in simulation.

### ISSUE-A02: `nvdla2csb_valid` with no read pending

**Status:** open, classified as a protocol violation of the NVDLA side, not a DUT defect.

If `nvdla2csb_valid` = 1 while a read is in ACCESS but the request has not been accepted, `pready` rises early with unrelated data and the flag logic can mis-sequence. If it pulses with no read at all, the DUT ignores it (flag clear, `pready` already 1).

- **Expected behavior:** the testbench responder never does this.
- **Detection:** assertion A08 on the responder. No DUT test.

### ISSUE-A03: No `pslverr`

**Status:** closed, by design. NVDLA does not report CSB errors and reads from unmapped space return 0, so accesses to wrong addresses are not flagged at module level. How the wrapper ties `pslverr` off is an integration matter, outside this module.

## 6. Verification Conventions

- Standard tests use an APB master that follows the protocol: SETUP, then ACCESS held until `pready`, the next transfer starting after `pready`.
- Expected values come from the APB side (driver intent confirmed by the APB monitor) and from the spec in section 3, never copied from the RTL. When the RTL differs from the spec, the difference is recorded and sent to the designer.
- The fake CSB responder is configured by three knobs: `ready_pct` (probability `csb2nvdla_ready` = 1), `rd_lat_min` and `rd_lat_max`. Standard tests keep `rd_lat_min` >= 1 (R10).
- Unwritten locations in the responder return a value computable from the address, so reads of unwritten cells are checkable.
- `prdata` is checked only in the `pready` cycle of a read.
- Reset is applied at power-up and inside T04; reset during a transfer discards it, and the scoreboard drops unfinished transactions.
- Address bits `[1:0]` and `[31:18]` are driven non-zero in directed and random tests to prove they are ignored (R02).
- The read latency L is measured once with the real `csb_master` in simulation and the responder range is updated if needed (ISSUE-A01).
