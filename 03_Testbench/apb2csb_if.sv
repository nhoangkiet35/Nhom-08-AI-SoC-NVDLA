// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_if.sv
// Description  : Interface with clocking blocks and SVA
// Author       : Thieu Thanh TRUNG and Claude
// Owner        : Thieu Thanh TRUNG
// Created Date : 2026-11-25
// Revision     : Rev_02
// Last Modified: 2026-12-03
// Modified By  : Thieu Thanh TRUNG and Claude
// Contributors : Thieu Thanh TRUNG
// Status       : Under Review
// Revision History:
// Rev_01 | Thieu Thanh TRUNG | Initial implementation
// Rev_02 | Thieu Thanh TRUNG and Claude | Added file header
// ============================================================
// apb2csb_if.sv - interface: pins, clocking blocks, reset task, assertions A01-A08
`include "uvm_macros.svh"
`include "apb2csb_defs.svh"

interface apb2csb_if (input logic pclk);
  import uvm_pkg::*;

  // ---------------------------------------------------------------- pins
  logic        prstn = 1'b0;           // driven by apply_reset()

  // APB side (driven by the APB driver through apb_cb)
  logic        psel    = 1'b0;
  logic        penable = 1'b0;
  logic        pwrite  = 1'b0;
  logic [31:0] paddr   = 32'h0;
  logic [31:0] pwdata  = 32'h0;

  // DUT outputs
  wire  [31:0] prdata;
  wire         pready;
  wire         csb2nvdla_valid;
  wire  [15:0] csb2nvdla_addr;
  wire  [31:0] csb2nvdla_wdat;
  wire         csb2nvdla_write;
  wire         csb2nvdla_nposted;

  // Fake NVDLA side: registers driven by the CSB responder through csb_cb
  logic        ready_q     = 1'b0;
  logic        rsp_valid_q = 1'b0;
  logic [31:0] rsp_data_q  = 32'h0;

  // T07 only: answer a read in the same cycle it is accepted (latency 0)
  logic        lat0_en = 1'b0;

  // DUT inputs seen by the DUT
  wire         csb2nvdla_ready;
  wire         nvdla2csb_valid;
  wire  [31:0] nvdla2csb_data;

  assign csb2nvdla_ready = ready_q;
  assign nvdla2csb_valid = lat0_en ? (csb2nvdla_valid & csb2nvdla_ready & ~csb2nvdla_write)
                                   : rsp_valid_q;
  assign nvdla2csb_data  = lat0_en ? `APB2CSB_DEFAULT_DATA(csb2nvdla_addr)
                                   : rsp_data_q;

  // ----------------------------------------------------- clocking blocks
  clocking apb_cb @(posedge pclk);
    default input #1step output #1;
    output psel, penable, pwrite, paddr, pwdata;
    input  prdata, pready, prstn;
  endclocking

  clocking csb_cb @(posedge pclk);
    default input #1step output #1;
    output ready_q, rsp_valid_q, rsp_data_q;
    input  csb2nvdla_valid, csb2nvdla_ready, csb2nvdla_addr, csb2nvdla_wdat,
           csb2nvdla_write, csb2nvdla_nposted, prstn;
  endclocking

  clocking mon_cb @(posedge pclk);
    default input #1step;
    input psel, penable, pwrite, paddr, pwdata, prdata, pready,
          csb2nvdla_valid, csb2nvdla_ready, csb2nvdla_addr, csb2nvdla_wdat,
          csb2nvdla_write, csb2nvdla_nposted, nvdla2csb_valid, nvdla2csb_data,
          prstn;
  endclocking

  // --------------------------------------------------------------- reset
  // Asserts prstn low for 'cycles' clock edges (use >= 2 so the driver and
  // the monitors always see it), then releases it.
  task automatic apply_reset(int unsigned cycles);
    @(posedge pclk);
    #1 prstn = 1'b0;
    repeat (cycles) @(posedge pclk);
    #1 prstn = 1'b1;
  endtask

  // --------------------------------- pins-only helper state for assertions
  // rd_pending: a read request was accepted and its data has not come back.
  bit rd_pending;
  // first_rd_open: reset was released and no read was accepted since.
  bit first_rd_open;

  always @(posedge pclk or negedge prstn) begin
    if (!prstn) begin
      rd_pending    <= 1'b0;
      first_rd_open <= 1'b1;
    end else begin
      if (csb2nvdla_valid && csb2nvdla_ready && !csb2nvdla_write) begin
        rd_pending    <= 1'b1;
        first_rd_open <= 1'b0;
      end else if (nvdla2csb_valid) begin
        rd_pending <= 1'b0;
      end
    end
  end

  // SVA failure reporter: prints the first 10 only, so a broken DUT (or a
  // mutation) cannot flood the log; the total is printed at the end ([SVAR]).
  int unsigned sva_errs;
  function void sva_err(string m);
    sva_errs++;
	if ($test$plusargs("SVA_OFF")) return;  
    if (sva_errs <= 10) `uvm_error("SVA", m)
    else if (sva_errs == 11) $display("SVA: further assertion failures are counted but not printed");
  endfunction

  // pass / cover hit counters, printed at the end of the simulation ([SVAR])
  int unsigned pc[11];
  int unsigned cc[3];

  // ------------------------------------------------------------ assertions
  // A01 (R02): request fields follow the APB side
  a01_fields: assert property (@(posedge pclk) disable iff (!prstn)
    csb2nvdla_valid |-> (csb2nvdla_write == pwrite && csb2nvdla_addr == paddr[17:2])) pc[0]++;
    else sva_err("A01: CSB write/addr do not follow pwrite/paddr[17:2]");

  // A02 (R07): valid only in the APB ACCESS phase
  a02_valid_in_access: assert property (@(posedge pclk) disable iff (!prstn)
    csb2nvdla_valid |-> (psel && penable)) pc[1]++;
    else sva_err("A02: csb2nvdla_valid outside APB ACCESS");

  // A03 (R02): writes are always posted
  a03_posted: assert property (@(posedge pclk) disable iff (!prstn)
    csb2nvdla_nposted == 1'b0) pc[2]++;
    else sva_err("A03: csb2nvdla_nposted is not 0");

  // A04 (R06): no second request while read data is pending
  a04_no_reissue: assert property (@(posedge pclk) disable iff (!prstn)
    (!pwrite && rd_pending) |-> !csb2nvdla_valid) pc[3]++;
    else sva_err("A04: read request issued while read data is pending");

  // A05 (R08): pready follows the CSB side during ACCESS
  a05_pready_wr: assert property (@(posedge pclk) disable iff (!prstn)
    (psel && penable && pwrite) |-> (pready == csb2nvdla_ready)) pc[4]++;
    else sva_err("A05: write pready != csb2nvdla_ready");

  a05_pready_rd: assert property (@(posedge pclk) disable iff (!prstn)
    (psel && penable && !pwrite) |-> (pready == nvdla2csb_valid)) pc[5]++;
    else sva_err("A05: read pready != nvdla2csb_valid");

  // A06 (R09): idle behaviour, first read after reset, no X
  a06_idle: assert property (@(posedge pclk) disable iff (!prstn)
    !psel |-> (!csb2nvdla_valid)) pc[6]++;
    else sva_err("A06: valid/pready wrong while psel = 0");

  a06_first_read: assert property (@(posedge pclk) disable iff (!prstn)
    (first_rd_open && psel && penable && !pwrite) |-> csb2nvdla_valid) pc[7]++;
    else sva_err("A06: first read after reset did not issue a request");

  a06_no_x: assert property (@(posedge pclk) disable iff (!prstn)
    !$isunknown({csb2nvdla_valid, pready, csb2nvdla_write, csb2nvdla_nposted})) pc[8]++;
    else sva_err("A06: X on DUT control outputs");

  // A07 (R10): NVDLA side does not answer in the cycle of acceptance (not a DUT check)
  a07_lat_ge1: assert property (@(posedge pclk) disable iff (!prstn || lat0_en)
    (csb2nvdla_valid && csb2nvdla_ready && !csb2nvdla_write) |-> !nvdla2csb_valid) pc[9]++;
    else sva_err("A07: read data returned in the same cycle as the request");

  // A08 (ISSUE-A02): read data only while a read is pending (not a DUT check)
  a08_rsp_only_if_pending: assert property (@(posedge pclk) disable iff (!prstn || lat0_en)
    nvdla2csb_valid |-> rd_pending) pc[10]++;
    else sva_err("A08: nvdla2csb_valid without a pending read");

  // Non-vacuity: the interesting situations really happened
  c_write_wait : cover property (@(posedge pclk) disable iff (!prstn)
    psel && penable && pwrite && !csb2nvdla_ready);
  c_read_wait  : cover property (@(posedge pclk) disable iff (!prstn)
    rd_pending && !nvdla2csb_valid);
  c_read_done  : cover property (@(posedge pclk) disable iff (!prstn)
    psel && penable && !pwrite && pready);

  // plain counters for the three situations (deterministic, tool independent)
  always @(posedge pclk) if (prstn) begin
    if (psel && penable && pwrite && !csb2nvdla_ready) cc[0]++;
    if (rd_pending && !nvdla2csb_valid)                cc[1]++;
    if (psel && penable && !pwrite && pready)          cc[2]++;
  end

  // independent counters for a06_first_read (cross-check of its pass count)
  int unsigned fr_ante, fr_valid, fr_acc, fr_wait, rst_rel;
  always @(posedge prstn) rst_rel++;
  always @(posedge pclk) if (prstn) begin
    if (first_rd_open && psel && penable && !pwrite) begin
      fr_ante++;
      if (csb2nvdla_valid)  fr_valid++;
      if (csb2nvdla_valid && csb2nvdla_ready) fr_acc++;
      if (csb2nvdla_valid && !csb2nvdla_ready) fr_wait++;
    end
  end

  final begin
    $display("[SVAR] assertion failures (total) = %0d", sva_errs);
    $display("[SVAR] assert a01_fields               non-vacuous passes = %0d", pc[0]);
    $display("[SVAR] assert a02_valid_in_access      non-vacuous passes = %0d", pc[1]);
    $display("[SVAR] assert a03_posted               non-vacuous passes = %0d", pc[2]);
    $display("[SVAR] assert a04_no_reissue           non-vacuous passes = %0d", pc[3]);
    $display("[SVAR] assert a05_pready_wr            non-vacuous passes = %0d", pc[4]);
    $display("[SVAR] assert a05_pready_rd            non-vacuous passes = %0d", pc[5]);
    $display("[SVAR] assert a06_idle                 non-vacuous passes = %0d", pc[6]);
    $display("[SVAR] assert a06_first_read           non-vacuous passes = %0d", pc[7]);
    $display("[SVAR] assert a06_no_x                 non-vacuous passes = %0d", pc[8]);
    $display("[SVAR] assert a07_lat_ge1              non-vacuous passes = %0d", pc[9]);
    $display("[SVAR] assert a08_rsp_only_if_pending  non-vacuous passes = %0d", pc[10]);
    $display("[SVAR] cover  c_write_wait             cycles = %0d", cc[0]);
    $display("[SVAR] cover  c_read_wait              cycles = %0d", cc[1]);
    $display("[SVAR] cover  c_read_done              cycles = %0d", cc[2]);
    $display("[SVAR] first_read: reset releases = %0d, antecedent cycles = %0d, with valid = %0d, accepted = %0d, waiting for ready = %0d",
             rst_rel, fr_ante, fr_valid, fr_acc, fr_wait);
  end
endinterface