// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_seqs.sv
// Description  : Sequences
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
// apb2csb_seqs.sv - sequences used by the tests
// ---------------------------------------------------------------- base
class apb2csb_base_seq extends uvm_sequence #(apb_item);
  `uvm_object_utils(apb2csb_base_seq)

  function new(string name = "apb2csb_base_seq");
    super.new(name);
  endfunction

  // directed transfer
  task xfer(bit write, bit [31:0] addr, bit [31:0] data, int unsigned gap = 0);
    apb_item it = apb_item::type_id::create("it");
    start_item(it);
    it.write = write;
    it.set_addr(addr);
    it.data  = data;
    it.gap   = gap;
    finish_item(it);
  endtask

  task wr(bit [31:0] addr, bit [31:0] data, int unsigned gap = 0);
    xfer(1'b1, addr, data, gap);
  endtask

  task rd(bit [31:0] addr, int unsigned gap = 0);
    xfer(1'b0, addr, 32'h0, gap);
  endtask

  // random transfer (constraints are in apb_item)
  task rand_xfer(string where = "");
    apb_item it = apb_item::type_id::create("it");
    start_item(it);
    if (!it.randomize())
      `uvm_fatal("RAND", {"randomize failed ", where})
    finish_item(it);
  endtask
endclass

// ------------------------------------------------- T01: smoke, one write + one read
class apb2csb_basic_seq extends apb2csb_base_seq;
  `uvm_object_utils(apb2csb_basic_seq)
  function new(string name = "apb2csb_basic_seq"); super.new(name); endfunction
  task body();
    wr(32'h0000_5010, 32'h1234_5678, 2);
    rd(32'h0000_5010, 2);
  endtask
endclass

// ------------------------------------------------- T02 / T06: random traffic
class apb2csb_rand_seq extends apb2csb_base_seq;
  `uvm_object_utils(apb2csb_rand_seq)
  int unsigned n = 300;
  function new(string name = "apb2csb_rand_seq"); super.new(name); endfunction
  task body();
    repeat (n) rand_xfer("rand_seq");
  endtask
endclass

// ------------------------------------------------- T03: corner cases
class apb2csb_corner_seq extends apb2csb_base_seq;
  `uvm_object_utils(apb2csb_corner_seq)
  function new(string name = "apb2csb_corner_seq"); super.new(name); endfunction

  task body();
    bit [31:0] addrs [8] = '{32'h0000_0004, 32'h0000_2000, 32'h0000_5010, 32'h0000_7004,
                             32'h0000_B048, 32'h0000_D00C, 32'h0001_0000, 32'h0003_FFFC};
    bit [31:0] patt  [3] = '{32'hA5A5_5A5A, 32'h0000_0000, 32'hFFFF_FFFF};
    bit [31:0] d;
    int unsigned k;

    // 1) write then read each of the 8 real addresses (16 commands)
    foreach (addrs[i]) begin
      d = {i[3:0], 28'h123_4567} ^ addrs[i];
      wr(addrs[i], d, 0);
      rd(addrs[i], 0);
    end

    // 2) data 0 and 0xFFFF_FFFF at 0x0004 (4 commands)
    wr(32'h0000_0004, 32'h0000_0000, 1);
    rd(32'h0000_0004, 0);
    wr(32'h0000_0004, 32'hFFFF_FFFF, 1);
    rd(32'h0000_0004, 0);

    // 3) unwritten cell (1 command)
    rd(32'h0000_3F00, 1);

    // 4) aliasing: upper bits ignored, must return what was written at 0x0004 (1 command)
    rd(32'hFFFC_0004, 0);

    // 5) 20 write->read pairs back to back (40 commands)
    repeat (20) begin
      k = $urandom_range(7);
      d = $urandom;
      wr(addrs[k], d, 0);
      rd(addrs[k], 0);
    end
  endtask
endclass

// ------------------------------------------------- T05: full-speed write->read pairs
class apb2csb_b2b_seq extends apb2csb_base_seq;
  `uvm_object_utils(apb2csb_b2b_seq)
  int unsigned pairs = 100;
  function new(string name = "apb2csb_b2b_seq"); super.new(name); endfunction
  task body();
    bit [31:0] a, d;
    repeat (pairs) begin
      a = {$urandom_range(63), 2'b00};
      d = $urandom;
      wr(a, d, 0);
      rd(a, 0);
    end
  endtask
endclass

// ------------------------------------------------- T04 / T07 helper: one transfer
class apb2csb_one_seq extends apb2csb_base_seq;
  `uvm_object_utils(apb2csb_one_seq)
  bit        is_write = 1;
  bit [31:0] a        = 32'h0000_5010;
  bit [31:0] d        = 32'hCAFE_F00D;
  function new(string name = "apb2csb_one_seq"); super.new(name); endfunction
  task body();
    xfer(is_write, a, d, 0);
  endtask
endclass

// ------------------------------------------------- T07 helper: two reads
class apb2csb_two_reads_seq extends apb2csb_base_seq;
  `uvm_object_utils(apb2csb_two_reads_seq)
  function new(string name = "apb2csb_two_reads_seq"); super.new(name); endfunction
  task body();
    rd(32'h0000_0100, 1);
    rd(32'h0000_0104, 0);
  endtask
endclass
