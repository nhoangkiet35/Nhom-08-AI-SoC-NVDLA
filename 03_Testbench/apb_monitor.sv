// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb_monitor.sv
// Description  : APB monitor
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
// apb_monitor.sv - rebuilds APB transfers from the pins.
// Also announces a reset (global uvm_event "apb2csb_rst") and its kind.
class apb_monitor extends uvm_monitor;
  `uvm_component_utils(apb_monitor)

  virtual apb2csb_if vif;
  uvm_analysis_port #(apb_item) ap;
  uvm_analysis_port #(int)      rst_ap;   // carries a rst_kind_e value

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap     = new("ap", this);
    rst_ap = new("rst_ap", this);
    if (!uvm_config_db#(virtual apb2csb_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "apb_monitor: virtual interface not set")
  endfunction

  task run_phase(uvm_phase phase);
    uvm_event        rst_ev = uvm_event_pool::get_global_pool().get("apb2csb_rst");
    longint unsigned cycle     = 0;
    int unsigned     wait_cnt  = 0;
    int unsigned     idle_cnt  = 0;
    bit              prev_rstn = 0;
    bit              prev_sel  = 0, prev_en = 0, prev_wr = 0;
    apb_item         it;
    rst_kind_e       kind;

    forever begin
      @(vif.mon_cb);
      cycle++;

      if (vif.mon_cb.prstn !== 1'b1) begin
        if (prev_rstn) begin
          if (prev_sel && prev_en && prev_wr)       kind = RST_WR;
          else if (prev_sel && prev_en && !prev_wr) kind = RST_RD;
          else if (prev_sel && !prev_en)            kind = RST_SETUP;
          else                                      kind = RST_IDLE;
          rst_ap.write(int'(kind));
          rst_ev.trigger();
        end
        prev_rstn = 0;
        wait_cnt  = 0;
        idle_cnt  = 0;
        prev_sel  = 0; prev_en = 0; prev_wr = 0;
        continue;
      end
      prev_rstn = 1;

      if (vif.mon_cb.psel && vif.mon_cb.penable) begin
        if (vif.mon_cb.pready) begin
          it = apb_item::type_id::create("apb_mon_item");
          it.write       = vif.mon_cb.pwrite;
          it.set_addr(vif.mon_cb.paddr);
          it.data        = vif.mon_cb.pwdata;
          it.rdata       = vif.mon_cb.prdata;
          it.wait_cycles = wait_cnt;
          it.gap         = idle_cnt;
          it.cycle       = cycle;
          ap.write(it);
          wait_cnt = 0;
          idle_cnt = 0;
        end else begin
          wait_cnt++;
        end
      end else if (!vif.mon_cb.psel) begin
        idle_cnt++;
      end

      prev_sel = vif.mon_cb.psel;
      prev_en  = vif.mon_cb.penable;
      prev_wr  = vif.mon_cb.pwrite;
    end
  endtask
endclass