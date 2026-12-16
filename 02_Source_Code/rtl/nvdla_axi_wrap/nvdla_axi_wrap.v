// ============================================================================
// nvdla_axi_wrap.v  -  IP_SYSTEM_nvdla_axi_wrap_custom
// Thin WIRE-ONLY wrapper around NV_nvdla_wrapper (NVDLA nv_small) so that the
// Vivado block design sees standard interfaces:
//   APB  : APB3 slave  (from AXI APB Bridge v3.0, m_apb_*)  -> NVDLA CSB
//   M_AXI: AXI4 master (to AXI Protocol Converter #2 -> PS7 S_AXI_HP0)
// No logic, no registers:
//   - address 64 -> 32 bit   (PYNQ-Z2 DDR is below 4 GB)
//   - ID 8 -> 6 bit          (NVDLA MCIF drives {4'b0, axid[3:0]}; Protocol
//                             Converter needs equal ID width on both sides,
//                             PS7 HP0 ID is 6 bit) ; bid/rid zero-extended back
//   - len 4 -> 8 bit         (NVDLA bursts are at most 4 beats)
//   - size = 3 (8 bytes), burst = INCR (constants)
// Required define for the NVDLA RTL on FPGA: NV_FPGA_FIFOGEN.
// Port names follow the port table of the block diagram report (Nhom 8).
// Author: NVDLA PYNQ-Z2 project (custom), 2026-11-12
// ============================================================================
`timescale 1ns/1ps
module nvdla_axi_wrap (
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 core_clk CLK" *)
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF M_AXI:APB, ASSOCIATED_RESET rstn:csb_rstn" *)
    input  wire        core_clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 csb_clk CLK" *)
    input  wire        csb_clk,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 rstn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        rstn,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 csb_rstn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input  wire        csb_rstn,

    // ---------------- APB3 slave (CSB registers) ----------------
    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 APB PSEL" *)    input  wire        psel,
    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 APB PENABLE" *) input  wire        penable,
    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 APB PWRITE" *)  input  wire        pwrite,
    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 APB PADDR" *)   input  wire [31:0] paddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 APB PWDATA" *)  input  wire [31:0] pwdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 APB PRDATA" *)  output wire [31:0] prdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 APB PREADY" *)  output wire        pready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:apb:1.0 APB PSLVERR" *) output wire        pslverr,

    // ---------------- interrupt ----------------
    (* X_INTERFACE_INFO = "xilinx.com:signal:interrupt:1.0 dla_intr INTERRUPT" *)
    (* X_INTERFACE_PARAMETER = "SENSITIVITY LEVEL_HIGH" *)
    output wire        dla_intr,

    // ---------------- AXI4 master (DMA to DDR) ----------------
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWID" *)
    (* X_INTERFACE_PARAMETER = "PROTOCOL AXI4, DATA_WIDTH 64, ADDR_WIDTH 32, ID_WIDTH 6, MAX_BURST_LENGTH 4, SUPPORTS_NARROW_BURST 0, HAS_BURST 1, HAS_LOCK 0, HAS_CACHE 0, HAS_PROT 0, HAS_QOS 0, HAS_REGION 0, HAS_BRESP 1, HAS_RRESP 1, HAS_WSTRB 1" *)
    output wire [5:0]  m_axi_awid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWADDR" *)  output wire [31:0] m_axi_awaddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWLEN" *)   output wire [7:0]  m_axi_awlen,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWSIZE" *)  output wire [2:0]  m_axi_awsize,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWBURST" *) output wire [1:0]  m_axi_awburst,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWVALID" *) output wire        m_axi_awvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI AWREADY" *) input  wire        m_axi_awready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WDATA" *)   output wire [63:0] m_axi_wdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WSTRB" *)   output wire [7:0]  m_axi_wstrb,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WLAST" *)   output wire        m_axi_wlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WVALID" *)  output wire        m_axi_wvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI WREADY" *)  input  wire        m_axi_wready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BID" *)     input  wire [5:0]  m_axi_bid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BRESP" *)   input  wire [1:0]  m_axi_bresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BVALID" *)  input  wire        m_axi_bvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI BREADY" *)  output wire        m_axi_bready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARID" *)    output wire [5:0]  m_axi_arid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARADDR" *)  output wire [31:0] m_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARLEN" *)   output wire [7:0]  m_axi_arlen,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARSIZE" *)  output wire [2:0]  m_axi_arsize,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARBURST" *) output wire [1:0]  m_axi_arburst,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARVALID" *) output wire        m_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI ARREADY" *) input  wire        m_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RID" *)     input  wire [5:0]  m_axi_rid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RDATA" *)   input  wire [63:0] m_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RRESP" *)   input  wire [1:0]  m_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RLAST" *)   input  wire        m_axi_rlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RVALID" *)  input  wire        m_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 M_AXI RREADY" *)  output wire        m_axi_rready
);

    wire [7:0]  awid8, arid8;
    wire [3:0]  awlen4, arlen4;
    wire [63:0] awaddr64, araddr64;

    NV_nvdla_wrapper u_nvdla (
        .core_clk(core_clk), .csb_clk(csb_clk), .rstn(rstn), .csb_rstn(csb_rstn),
        .dla_intr(dla_intr),
        .nvdla_core2dbb_aw_awvalid(m_axi_awvalid), .nvdla_core2dbb_aw_awready(m_axi_awready),
        .nvdla_core2dbb_aw_awid(awid8), .nvdla_core2dbb_aw_awlen(awlen4),
        .nvdla_core2dbb_aw_awsize(), .nvdla_core2dbb_aw_awaddr(awaddr64),
        .nvdla_core2dbb_w_wvalid(m_axi_wvalid), .nvdla_core2dbb_w_wready(m_axi_wready),
        .nvdla_core2dbb_w_wdata(m_axi_wdata), .nvdla_core2dbb_w_wstrb(m_axi_wstrb), .nvdla_core2dbb_w_wlast(m_axi_wlast),
        .nvdla_core2dbb_ar_arvalid(m_axi_arvalid), .nvdla_core2dbb_ar_arready(m_axi_arready),
        .nvdla_core2dbb_ar_arid(arid8), .nvdla_core2dbb_ar_arlen(arlen4),
        .nvdla_core2dbb_ar_arsize(), .nvdla_core2dbb_ar_araddr(araddr64),
        .nvdla_core2dbb_b_bvalid(m_axi_bvalid), .nvdla_core2dbb_b_bready(m_axi_bready),
        .nvdla_core2dbb_b_bid({2'b00, m_axi_bid}),
        .nvdla_core2dbb_r_rvalid(m_axi_rvalid), .nvdla_core2dbb_r_rready(m_axi_rready),
        .nvdla_core2dbb_r_rid({2'b00, m_axi_rid}), .nvdla_core2dbb_r_rlast(m_axi_rlast),
        .nvdla_core2dbb_r_rdata(m_axi_rdata),
        // fixed side-band outputs of NV_nvdla_wrapper: not used
        .m_axi_awburst(), .m_axi_awlock(), .m_axi_awcache(), .m_axi_awprot(), .m_axi_awqos(),
        .m_axi_awuser(), .m_axi_wuser(), .m_axi_bresp(m_axi_bresp), .m_axi_buser(1'b0),
        .m_axi_arburst(), .m_axi_arlock(), .m_axi_arcache(), .m_axi_arprot(), .m_axi_arqos(),
        .m_axi_aruser(), .m_axi_rresp(m_axi_rresp), .m_axi_ruser(1'b0),
        .psel(psel), .penable(penable), .pwrite(pwrite), .paddr(paddr), .pwdata(pwdata),
        .prdata(prdata), .pready(pready), .pslverr(pslverr));

    assign m_axi_awid    = awid8[5:0];
    assign m_axi_arid    = arid8[5:0];
    assign m_axi_awaddr  = awaddr64[31:0];
    assign m_axi_araddr  = araddr64[31:0];
    assign m_axi_awlen   = {4'b0000, awlen4};
    assign m_axi_arlen   = {4'b0000, arlen4};
    assign m_axi_awsize  = 3'd3;
    assign m_axi_arsize  = 3'd3;
    assign m_axi_awburst = 2'b01;
    assign m_axi_arburst = 2'b01;

endmodule
