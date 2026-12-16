// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_pkg.sv
// Description  : Testbench package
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
// apb2csb_pkg.sv - package that collects every testbench file.
// Order matters: types and cfg first, then items, agents, scoreboard,
// coverage, env, sequences, tests.
package apb2csb_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  `include "apb2csb_defs.svh"

  // kind of reset seen by the APB monitor (for coverage)
  typedef enum int { RST_IDLE = 0, RST_WR = 1, RST_RD = 2, RST_SETUP = 3 } rst_kind_e;

  // data the fake CSB slave returns for a never-written location
  function automatic bit [31:0] default_data(bit [15:0] a);
    return `APB2CSB_DEFAULT_DATA(a);
  endfunction

  `include "apb2csb_cfg.sv"

  `include "apb_item.sv"
  `include "csb_item.sv"

  `include "apb_driver.sv"
  `include "apb_monitor.sv"
  `include "apb_agent.sv"

  `include "csb_responder.sv"
  `include "csb_monitor.sv"
  `include "csb_agent.sv"

  `include "apb2csb_scoreboard.sv"
  `include "apb2csb_coverage.sv"
  `include "apb2csb_env.sv"

  `include "apb2csb_seqs.sv"
  `include "apb2csb_tests.sv"
endpackage