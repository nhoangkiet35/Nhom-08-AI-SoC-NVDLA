// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : csb_responder.sv
// Description  : CSB responder (fake NVDLA)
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
// csb_responder.sv - fake NVDLA on the CSB side.
//  * csb2nvdla_ready: random per cycle, probability cfg.ready_pct
//  * writes are stored in mem[]
//  * reads are answered after a random latency rd_lat_min..rd_lat_max (>= 1)
//    through nvdla2csb_valid / nvdla2csb_data (one-cycle pulse, in order)
//  * locations never written return `APB2CSB_DEFAULT_DATA(addr)
// Latency 0 (T07) is produced inside the interface (vif.lat0_en), not here.
class csb_responder extends uvm_component;
  `uvm_component_utils(csb_responder)

  virtual apb2csb_if vif;
  apb2csb_cfg        cfg;

  bit [31:0]   mem [bit [15:0]];

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual apb2csb_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "csb_responder: virtual interface not set")
    if (!uvm_config_db#(apb2csb_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "csb_responder: cfg not set")
  endfunction

  function bit pick_ready();
    return ($urandom_range(99) < cfg.ready_pct);
  endfunction

  function int unsigned pick_lat();
    int unsigned lo = (cfg.rd_lat_min < 1) ? 1 : cfg.rd_lat_min;
    int unsigned hi = (cfg.rd_lat_max < lo) ? lo : cfg.rd_lat_max;
    return $urandom_range(hi, lo);
  endfunction

  function bit [31:0] read_mem(bit [15:0] a);
    return mem.exists(a) ? mem[a] : default_data(a);
  endfunction

  task run_phase(uvm_phase phase);
    bit          pending   = 0;
    int unsigned wait_cnt  = 0;
    bit [31:0]   pend_data = 0;
    bit          deliver;
    bit [31:0]   rd_data;
    int unsigned lat;
    bit [15:0]   a;

    vif.csb_cb.ready_q     <= 1'b0;
    vif.csb_cb.rsp_valid_q <= 1'b0;

    forever begin
      @(vif.csb_cb);

      if (vif.csb_cb.prstn !== 1'b1) begin
        pending = 0;
        vif.csb_cb.rsp_valid_q <= 1'b0;
        vif.csb_cb.ready_q     <= pick_ready();
        continue;
      end

      deliver = 0;
      rd_data = 0;

      // 1) a read accepted earlier may be due now
      if (pending) begin
        if (wait_cnt == 0) begin
          deliver = 1;
          rd_data = pend_data;
          pending = 0;
        end else begin
          wait_cnt--;
        end
      end

      // 2) a request accepted in the cycle that just ended
      if (vif.csb_cb.csb2nvdla_valid === 1'b1 && vif.csb_cb.csb2nvdla_ready === 1'b1) begin
        a = vif.csb_cb.csb2nvdla_addr;
        if (vif.csb_cb.csb2nvdla_write) begin
          mem[a] = vif.csb_cb.csb2nvdla_wdat;
        end else if (!vif.lat0_en) begin
          if (deliver || pending)
            `uvm_error("RESP", "second read accepted while a read is still pending")
          lat = pick_lat();
          if (lat == 1) begin
            deliver = 1;
            rd_data = read_mem(a);
          end else begin
            pending   = 1;
            wait_cnt  = lat - 2;
            pend_data = read_mem(a);
          end
        end
      end

      // 3) drive the next cycle
      vif.csb_cb.rsp_valid_q <= deliver;
      if (deliver) vif.csb_cb.rsp_data_q <= rd_data;
      vif.csb_cb.ready_q <= pick_ready();
    end
  endtask
endclass
