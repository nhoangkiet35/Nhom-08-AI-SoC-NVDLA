// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_env.sv
// Description  : UVM environment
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
// apb2csb_env.sv - agents + scoreboard + coverage
class apb2csb_env extends uvm_env;
  `uvm_component_utils(apb2csb_env)

  apb_agent            apb_agt;
  csb_agent            csb_agt;
  apb2csb_scoreboard   scb;
  apb2csb_coverage     cov;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    apb_agt = apb_agent::type_id::create("apb_agt", this);
    csb_agt = csb_agent::type_id::create("csb_agt", this);
    scb     = apb2csb_scoreboard::type_id::create("scb", this);
    cov     = apb2csb_coverage::type_id::create("cov", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    apb_agt.mon.ap.connect(scb.apb_fifo.analysis_export);
    apb_agt.mon.ap.connect(cov.analysis_export);
    apb_agt.mon.rst_ap.connect(cov.rst_export);
    csb_agt.mon.req_ap.connect(scb.req_fifo.analysis_export);
    csb_agt.mon.rsp_ap.connect(scb.rsp_fifo.analysis_export);
  endfunction
endclass
