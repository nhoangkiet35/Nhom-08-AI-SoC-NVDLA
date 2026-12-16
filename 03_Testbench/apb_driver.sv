// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb_driver.sv
// Description  : APB master driver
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
// apb_driver.sv - APB master: SETUP then ACCESS, waits for pready.
// Gives up on a transfer (item.aborted = 1) when reset is seen or the
// watchdog (check C10) expires.
class apb_driver extends uvm_driver #(apb_item);
  `uvm_component_utils(apb_driver)

  virtual apb2csb_if vif;
  apb2csb_cfg        cfg;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(virtual apb2csb_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "apb_driver: virtual interface not set")
    if (!uvm_config_db#(apb2csb_cfg)::get(this, "", "cfg", cfg))
      `uvm_fatal("NOCFG", "apb_driver: cfg not set")
  endfunction

  task run_phase(uvm_phase phase);
    vif.apb_cb.psel    <= 1'b0;
    vif.apb_cb.penable <= 1'b0;
    forever begin
      seq_item_port.get_next_item(req);
      drive(req);
      seq_item_port.item_done();
    end
  endtask

  task wait_reset_release();
    while (vif.prstn !== 1'b1) @(vif.apb_cb);
  endtask

  task abort(apb_item t);
    vif.apb_cb.psel    <= 1'b0;
    vif.apb_cb.penable <= 1'b0;
    t.aborted = 1'b1;
  endtask

  task drive(apb_item t);
    t.aborted     = 1'b0;
    t.wait_cycles = 0;

    wait_reset_release();
    repeat (t.gap) @(vif.apb_cb);
    wait_reset_release();

    // SETUP phase
    vif.apb_cb.psel    <= 1'b1;
    vif.apb_cb.penable <= 1'b0;
    vif.apb_cb.pwrite  <= t.write;
    vif.apb_cb.paddr   <= t.addr;
    vif.apb_cb.pwdata  <= t.data;
    @(vif.apb_cb);
    if (!vif.apb_cb.prstn) begin abort(t); return; end

    // ACCESS phase, held until pready
    vif.apb_cb.penable <= 1'b1;
    forever begin
      @(vif.apb_cb);
      if (!vif.apb_cb.prstn) begin abort(t); return; end
      if (vif.apb_cb.pready) break;
      t.wait_cycles++;
      if (cfg.wd_en && t.wait_cycles > cfg.wd_limit) begin
        `uvm_error("C10", $sformatf("watchdog: no pready after %0d cycles (%s)",
                                    t.wait_cycles, t.convert2string()))
        abort(t);
        return;
      end
    end
    t.rdata = vif.apb_cb.prdata;
    vif.apb_cb.psel    <= 1'b0;
    vif.apb_cb.penable <= 1'b0;
  endtask
endclass
