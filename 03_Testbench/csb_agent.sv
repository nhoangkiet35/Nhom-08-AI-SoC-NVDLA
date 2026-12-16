// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : csb_agent.sv
// Description  : CSB slave agent (responder, monitor)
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
// csb_agent.sv - CSB slave agent: responder (fake NVDLA) + monitor
class csb_agent extends uvm_agent;
  `uvm_component_utils(csb_agent)

  csb_responder rsp;
  csb_monitor   mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    mon = csb_monitor::type_id::create("mon", this);
    if (get_is_active() == UVM_ACTIVE)
      rsp = csb_responder::type_id::create("rsp", this);
  endfunction
endclass
