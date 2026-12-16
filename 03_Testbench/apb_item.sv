// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb_item.sv
// Description  : APB transfer item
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
// apb_item.sv - one APB transfer
class apb_item extends uvm_sequence_item;
  `uvm_object_utils(apb_item)

  // ---- stimulus
  rand bit          write;
  rand bit [31:0]   data;           // write data (also driven on pwdata for reads)
  rand int unsigned gap;            // idle cycles before the transfer
  // address is built from three parts so that distributions are easy to write
  rand bit [13:0]   a_hi;           // paddr[31:18]
  rand bit [15:0]   a_word;         // paddr[17:2]
  rand bit [1:0]    a_off;          // paddr[1:0]
  bit [31:0]        addr;           // final byte address

  // ---- results (filled by driver / monitor)
  bit [31:0]        rdata;
  int unsigned      wait_cycles;    // ACCESS cycles with pready = 0
  bit               aborted;        // driver gave up (reset or watchdog)
  longint unsigned  cycle;          // monitor: cycle number of the pready cycle

  // defaults: aligned, mostly low addresses, mostly back-to-back
  constraint c_off  { a_off dist { 2'b00 :/ 85, [2'b01:2'b11] :/ 15 }; }  // paddr[1:0] is ignored by the DUT
  constraint c_hi   { a_hi dist { 14'd0 :/ 70, [14'd1:14'h3FFF] :/ 30 }; }
  constraint c_word { a_word dist { [16'd0:16'd31] :/ 60, [16'd32:16'hFFFF] :/ 40 }; }
  constraint c_data { data dist { 32'h0 :/ 10, 32'hFFFF_FFFF :/ 10,
                                  [32'h1:32'hFFFF_FFFE] :/ 80 }; }
  constraint c_gap  { gap dist { 0 :/ 60, [1:5] :/ 40 }; }

  function new(string name = "apb_item");
    super.new(name);
  endfunction

  function void post_randomize();
    addr = {a_hi, a_word, a_off};
  endfunction

  // for directed use: set the byte address directly
  function void set_addr(bit [31:0] a);
    addr   = a;
    a_hi   = a[31:18];
    a_word = a[17:2];
    a_off  = a[1:0];
  endfunction

  function string convert2string();
    return $sformatf("%s addr=0x%08h data=0x%08h rdata=0x%08h gap=%0d wait=%0d%s",
                     write ? "WR" : "RD", addr, data, rdata, gap, wait_cycles,
                     aborted ? " ABORTED" : "");
  endfunction
endclass