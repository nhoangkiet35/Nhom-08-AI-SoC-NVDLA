// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb_agent.sv
// Description  : APB master agent (sequencer, driver, monitor)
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
// apb_agent.sv - APB master agent (sequencer + driver + monitor)
typedef uvm_sequencer #(apb_item) apb_sequencer;

class apb_agent extends uvm_agent;
  `uvm_component_utils(apb_agent)

  apb_sequencer sqr;
  apb_driver    drv;
  apb_monitor   mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon = apb_monitor::type_id::create("mon", this);
    if (get_is_active() == UVM_ACTIVE) begin
      sqr = apb_sequencer::type_id::create("sqr", this);
      drv = apb_driver::type_id::create("drv", this);
    end
  endfunction

  function void connect_phase(uvm_phase phase);
    if (get_is_active() == UVM_ACTIVE)
      drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction
endclass
