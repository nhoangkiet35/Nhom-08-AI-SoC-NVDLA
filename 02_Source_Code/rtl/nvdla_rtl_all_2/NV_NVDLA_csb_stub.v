// ================================================================
// File Name: NV_NVDLA_csb_stub.v  (custom, rtl_all_2, FPGA only)
// Generic CSB slave that answers every request with no registers.
// Protocol copied from NV_NVDLA_GLB_csb (same latency: 2 clocks):
//   req_pd[21:0]  addr     req_pd[53:22] wdat   req_pd[54] write
//   req_pd[55]    nposted  req_pd[56] srcpriv  req_pd[60:57] wrbe
//   req_pd[62:61] level
//   read          -> resp_pd = {1'b0, err=0, rdat=32'h0}
//   nposted write -> resp_pd = {1'b1, err=0, 32'h0}
//   posted write  -> no response
// ================================================================
module NV_NVDLA_csb_stub (
   nvdla_core_clk
  ,nvdla_core_rstn
  ,req_pvld
  ,req_prdy
  ,req_pd
  ,resp_valid
  ,resp_pd
  );
input         nvdla_core_clk;
input         nvdla_core_rstn;
input         req_pvld;
output        req_prdy;
input  [62:0] req_pd;
output        resp_valid;
output [33:0] resp_pd;

reg        req_vld;
reg        req_write;
reg        req_nposted;
reg        resp_valid;
reg [33:0] resp_pd;
wire       rsp_rd_vld;
wire       rsp_wr_vld;

assign req_prdy = 1'b1;

always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
        req_vld <= 1'b0;
    end else begin
        req_vld <= req_pvld;
    end
end
always @(posedge nvdla_core_clk) begin
    if (req_pvld == 1'b1) begin
        req_write   <= req_pd[54];
        req_nposted <= req_pd[55];
    end
end

assign rsp_rd_vld = req_vld & ~req_write;
assign rsp_wr_vld = req_vld & req_write & req_nposted;

always @(posedge nvdla_core_clk or negedge nvdla_core_rstn) begin
    if (!nvdla_core_rstn) begin
        resp_valid <= 1'b0;
    end else begin
        resp_valid <= rsp_rd_vld | rsp_wr_vld;
    end
end
always @(posedge nvdla_core_clk) begin
    if ((rsp_rd_vld | rsp_wr_vld) == 1'b1) begin
        resp_pd <= {rsp_wr_vld, 33'b0};
    end
end
endmodule
