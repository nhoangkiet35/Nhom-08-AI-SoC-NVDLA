// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_defs.svh
// Description  : Shared macros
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
// apb2csb_defs.svh - shared macros
`ifndef APB2CSB_DEFS_SVH
`define APB2CSB_DEFS_SVH

// Data the fake CSB slave returns for a location that was never written.
// A = 16-bit CSB word address.
`define APB2CSB_DEFAULT_DATA(A) {16'hD0D0, A}

`endif
