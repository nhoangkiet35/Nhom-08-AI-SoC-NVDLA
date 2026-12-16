// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_cfg.sv
// Description  : Shared configuration knobs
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
// apb2csb_cfg.sv - knobs shared by driver, responder and tests
class apb2csb_cfg extends uvm_object;
  `uvm_object_utils(apb2csb_cfg)

  // Fake NVDLA (CSB responder) knobs
  int unsigned ready_pct   = 100;  // probability (%) that csb2nvdla_ready = 1 in a cycle
  int unsigned rd_lat_min  = 1;    // read latency in cycles (>= 1, see R10)
  int unsigned rd_lat_max  = 1;

  // Watchdog (check C10), applied by the APB driver
  bit          wd_en       = 1;
  int unsigned wd_limit    = 2000; // max wait cycles for pready

  function new(string name = "apb2csb_cfg");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("ready_pct=%0d rd_lat=%0d..%0d wd_en=%0b wd_limit=%0d",
                     ready_pct, rd_lat_min, rd_lat_max, wd_en, wd_limit);
  endfunction
endclass
