// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : testbench.sv
// Description  : Testbench top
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
// testbench.sv - top for EDA Playground (Xcelium 25.03, UVM 1.2).
// Compiles design.sv + this file; every other file is pulled in by `include.
`include "uvm_macros.svh"
`include "apb2csb_defs.svh"
`include "apb2csb_if.sv"
`include "apb2csb_pkg.sv"

module tb_top;
  import uvm_pkg::*;
  import apb2csb_pkg::*;

  logic clk = 1'b0;
  always #5 clk = ~clk;

  apb2csb_if intf (.pclk(clk));

  // ---- DUT outputs go through a mutation layer (+APB2CSB_MUT=<n>, 0 = off) ----
  // The layer sits between the DUT and the interface, so it works with the
  // original RTL without editing it. M06/M07/M10 emulate an internal flag.
  wire [31:0] d_prdata;
  wire        d_pready;
  wire        d_valid;
  wire [15:0] d_addr;
  wire [31:0] d_wdat;
  wire        d_write;
  wire        d_nposted;

  NV_NVDLA_apb2csb dut (
    .pclk              (clk),
    .prstn             (intf.prstn),
    .psel              (intf.psel),
    .penable           (intf.penable),
    .pwrite            (intf.pwrite),
    .paddr             (intf.paddr),
    .pwdata            (intf.pwdata),
    .prdata            (d_prdata),
    .pready            (d_pready),
    .csb2nvdla_valid   (d_valid),
    .csb2nvdla_ready   (intf.csb2nvdla_ready),
    .csb2nvdla_addr    (d_addr),
    .csb2nvdla_wdat    (d_wdat),
    .csb2nvdla_write   (d_write),
    .csb2nvdla_nposted (d_nposted),
    .nvdla2csb_valid   (intf.nvdla2csb_valid),
    .nvdla2csb_data    (intf.nvdla2csb_data)
  );

  int mut = 0;
  initial begin
    void'($value$plusargs("APB2CSB_MUT=%d", mut));
    if (mut != 0) $display("MUTATION M%02d ACTIVE", mut);
    else          $display("MUTATION none (DUT outputs pass through unchanged)");
  end

  wire wr_acc = intf.psel & intf.penable &  intf.pwrite;
  wire rd_acc = intf.psel & intf.penable & ~intf.pwrite;

  // shadow of rd_trans_low for M07 / M10
  reg low_m;
  always @(posedge clk or negedge intf.prstn) begin
    if (!intf.prstn) begin
      if (mut != 10) low_m <= 1'b0;          // M10: reset does not clear it
    end else begin
      if (intf.nvdla2csb_valid & low_m & (mut != 7)) low_m <= 1'b0;   // M07: never cleared
      else if (intf.csb2nvdla_ready & rd_acc)        low_m <= 1'b1;
    end
  end
  initial low_m = 1'b0;

  reg [31:0] prdata_q;                         // M11: registered prdata
  always @(posedge clk) prdata_q <= d_prdata;

  wire valid_m = (mut == 6)               ? (intf.psel & intf.penable) :              // M06: flag never set
                 (mut == 7 || mut == 10)  ? (wr_acc | (rd_acc & ~low_m)) :           // M07 / M10
                 (mut == 8)               ? (d_valid | (intf.psel & ~intf.penable)) : // M08: valid in SETUP
                                            d_valid;

  assign intf.csb2nvdla_valid   = valid_m;
  assign intf.csb2nvdla_addr    = (mut == 1) ? intf.paddr[16:1] :                       // M01
                                  (mut == 5) ? {d_addr[15:1], d_addr[0] ^ intf.paddr[18]} : // M05
                                               d_addr;
  assign intf.csb2nvdla_wdat    = (mut == 4) ? {d_wdat[31:2], d_wdat[0], d_wdat[1]} :   // M04
                                               d_wdat;
  assign intf.csb2nvdla_write   = (mut == 3) ? ~d_write : d_write;                      // M03
  assign intf.csb2nvdla_nposted = (mut == 2) ? 1'b1 : d_nposted;                        // M02
  assign intf.pready            = (mut == 9 && wr_acc) ? 1'b1 : d_pready;               // M09
  assign intf.prdata            = (mut == 11) ? prdata_q : d_prdata;                    // M11

  // power-up reset
  initial intf.apply_reset(5);

  initial begin
    uvm_config_db#(virtual apb2csb_if)::set(null, "*", "vif", intf);
    run_test();
  end

  // safety net: stop a hung simulation (500 000 clock cycles)
  initial begin
    #5_000_000;
    $display("TB TIMEOUT: simulation stopped by tb_top");
    $finish;
  end

  initial begin
    $dumpfile("dump.vcd");
    $dumpvars(0, tb_top);
  end
endmodule