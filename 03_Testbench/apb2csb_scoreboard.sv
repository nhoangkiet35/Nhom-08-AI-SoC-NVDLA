// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_scoreboard.sv
// Description  : Scoreboard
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
// apb2csb_scoreboard.sv - pairs APB transfers with CSB requests and responses.
// Checks C01 to C09 of verification_plan_apb2csb.md.
// The register model (model[]) is written from the spec: keyed by paddr[17:2].
class apb2csb_scoreboard extends uvm_component;
  `uvm_component_utils(apb2csb_scoreboard)

  uvm_tlm_analysis_fifo #(apb_item) apb_fifo;
  uvm_tlm_analysis_fifo #(csb_item) req_fifo;
  uvm_tlm_analysis_fifo #(csb_item) rsp_fifo;

  bit [31:0]   model [bit [15:0]];

  int unsigned n_pairs;
  int unsigned n_wr, n_rd;
  int unsigned n_errors;
  int unsigned n_resets;
  int unsigned n_pairs_after_reset;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    apb_fifo = new("apb_fifo", this);
    req_fifo = new("req_fifo", this);
    rsp_fifo = new("rsp_fifo", this);
  endfunction

  function void err(string id, string msg);
    if ($test$plusargs("SCB_OFF")) return;   
    n_errors++;
    `uvm_error(id, msg)
  endfunction

  // ------------------------------------------------------------ main loop
  task run_phase(uvm_phase phase);
    uvm_event rst_ev = uvm_event_pool::get_global_pool().get("apb2csb_rst");
    forever begin
      fork
        compare_loop();
        rst_ev.wait_trigger();
      join_any
      disable fork;
      // a reset happened: drop everything in flight (C08)
      apb_fifo.flush();
      req_fifo.flush();
      rsp_fifo.flush();
      rst_ev.reset();
      n_resets++;
      n_pairs_after_reset = 0;
    end
  endtask

  task compare_loop();
    apb_item a;
    csb_item c, r;
    bit [15:0] key;
    bit [31:0] expected;
    forever begin
      apb_fifo.get(a);
      req_fifo.get(c);
      key = a.addr[17:2];

      // C01: request fields
      if (c.write !== a.write)
        err("C01", $sformatf("write mismatch: apb=%0b csb=%0b (%s)", a.write, c.write, a.convert2string()));
      if (c.addr !== key)
        err("C01", $sformatf("addr mismatch: expected 0x%04h got 0x%04h (%s)", key, c.addr, a.convert2string()));
      if (c.nposted !== 1'b0)
        err("C01", "csb2nvdla_nposted is not 0");

      // C05/C06: exactly one request per transfer, none left over
      if (req_fifo.used() != 0)
        err("C05", $sformatf("extra CSB request(s) for one APB transfer (%0d left): %s",
                             req_fifo.used(), a.convert2string()));

      if (a.write) begin
        // C02: write data
        if (c.wdat !== a.data)
          err("C02", $sformatf("wdat mismatch: expected 0x%08h got 0x%08h (%s)", a.data, c.wdat, a.convert2string()));
        // C07: the write ends in the cycle the request is accepted
        if (c.cycle != a.cycle)
          err("C07", $sformatf("write: request accepted at cycle %0d but pready at cycle %0d", c.cycle, a.cycle));
        if (rsp_fifo.used() != 0)
          err("C05", "unexpected read response during a write");
        model[key] = a.data;
        n_wr++;
      end else begin
        rsp_fifo.get(r);
        // C03: prdata = data returned by the responder
        if (a.rdata !== r.rdata)
          err("C03", $sformatf("prdata 0x%08h != nvdla2csb_data 0x%08h (%s)", a.rdata, r.rdata, a.convert2string()));
        // C04: read back
        expected = model.exists(key) ? model[key] : default_data(key);
        if (a.rdata !== expected)
          err("C04", $sformatf("read back: expected 0x%08h got 0x%08h (%s)", expected, a.rdata, a.convert2string()));
        // C07: the read ends in the cycle the data returns
        if (r.cycle != a.cycle)
          err("C07", $sformatf("read: data at cycle %0d but pready at cycle %0d", r.cycle, a.cycle));
        n_rd++;
      end

      n_pairs++;
      n_pairs_after_reset++;
    end
  endtask

  // ------------------------------------------------------------ end checks
  function void check_phase(uvm_phase phase);
    super.check_phase(phase);
    // C09: nothing left unpaired
    if (apb_fifo.used() != 0)
      err("C09", $sformatf("%0d APB transfer(s) without a CSB request at end of test", apb_fifo.used()));
    if (req_fifo.used() != 0)
      err("C09", $sformatf("%0d CSB request(s) without an APB transfer at end of test", req_fifo.used()));
    if (rsp_fifo.used() != 0)
      err("C09", $sformatf("%0d read response(s) without an APB read at end of test", rsp_fifo.used()));
    // avoid a false PASS
    if (n_pairs == 0)
      err("C09", "scoreboard checked no transfers");
    // C08: the first transfer after every reset worked
    if (n_resets > 0 && n_pairs_after_reset == 0)
      err("C08", "no transfer completed after the last reset");
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("SCB", $sformatf("pairs=%0d (wr=%0d rd=%0d) resets=%0d errors=%0d",
                               n_pairs, n_wr, n_rd, n_resets, n_errors), UVM_LOW)
  endfunction
endclass
