// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : csb_monitor.sv
// Description  : CSB monitor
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
// csb_monitor.sv - rebuilds accepted CSB requests and read responses from the pins
class csb_monitor extends uvm_monitor;
  `uvm_component_utils(csb_monitor)

  virtual apb2csb_if vif;
  uvm_analysis_port #(csb_item) req_ap;
  uvm_analysis_port #(csb_item) rsp_ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    req_ap = new("req_ap", this);
    rsp_ap = new("rsp_ap", this);
    if (!uvm_config_db#(virtual apb2csb_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "csb_monitor: virtual interface not set")
  endfunction

  task run_phase(uvm_phase phase);
    longint unsigned cycle = 0;
    csb_item it;
    forever begin
      @(vif.mon_cb);
      cycle++;
      if (vif.mon_cb.prstn !== 1'b1) continue;

      if (vif.mon_cb.csb2nvdla_valid === 1'b1 && vif.mon_cb.csb2nvdla_ready === 1'b1) begin
        it = csb_item::type_id::create("csb_req");
        it.is_rsp  = 0;
        it.write   = vif.mon_cb.csb2nvdla_write;
        it.addr    = vif.mon_cb.csb2nvdla_addr;
        it.wdat    = vif.mon_cb.csb2nvdla_wdat;
        it.nposted = vif.mon_cb.csb2nvdla_nposted;
        it.cycle   = cycle;
        req_ap.write(it);
      end

      if (vif.mon_cb.nvdla2csb_valid === 1'b1) begin
        it = csb_item::type_id::create("csb_rsp");
        it.is_rsp = 1;
        it.rdata  = vif.mon_cb.nvdla2csb_data;
        it.cycle  = cycle;
        rsp_ap.write(it);
      end
    end
  endtask
endclass
