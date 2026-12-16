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
