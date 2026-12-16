// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : csb_item.sv
// Description  : CSB request/response item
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
// csb_item.sv - one CSB request (accepted) or one read response
class csb_item extends uvm_sequence_item;
  `uvm_object_utils(csb_item)

  bit              is_rsp;      // 0: request, 1: read response
  bit              write;
  bit [15:0]       addr;
  bit [31:0]       wdat;
  bit              nposted;
  bit [31:0]       rdata;       // response data
  longint unsigned cycle;       // cycle number when accepted / returned

  function new(string name = "csb_item");
    super.new(name);
  endfunction

  function string convert2string();
    if (is_rsp)
      return $sformatf("RSP rdata=0x%08h cycle=%0d", rdata, cycle);
    return $sformatf("REQ %s addr=0x%04h wdat=0x%08h nposted=%0b cycle=%0d",
                     write ? "WR" : "RD", addr, wdat, nposted, cycle);
  endfunction
endclass
