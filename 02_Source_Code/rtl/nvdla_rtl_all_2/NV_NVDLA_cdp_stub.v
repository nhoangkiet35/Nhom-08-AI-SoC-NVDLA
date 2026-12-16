// ================================================================
// File Name: NV_NVDLA_cdp_stub.v  (custom, rtl_all_2, FPGA only)
// Stub for NV_NVDLA_cdp (LRN / CDP engine) used when NVDLA_ASIC is
// NOT defined. Same port list as NV_NVDLA_cdp.
//  - Both CSB ports (cdp, cdp_rdma) answer every request like a
//    normal register block: read -> data 0, non-posted write -> ack.
//    So the KMD never hangs on a CSB access to the CDP range.
//  - No DMA request is ever issued; read responses are accepted.
//  - Done interrupt is never raised: a loadable must NOT contain
//    a CDP op on this FPGA build (the driver would wait forever).
// ================================================================
module NV_NVDLA_cdp_stub (
   dla_clk_ovr_on_sync
  ,global_clk_ovr_on_sync
  ,tmc2slcg_disable_clock_gating
  ,nvdla_core_clk
  ,nvdla_core_rstn
  ,cdp2csb_resp_valid
  ,cdp2csb_resp_pd
  ,cdp2glb_done_intr_pd
  ,cdp2mcif_rd_cdt_lat_fifo_pop
  ,cdp2mcif_rd_req_valid
  ,cdp2mcif_rd_req_ready
  ,cdp2mcif_rd_req_pd
  ,cdp2mcif_wr_req_valid
  ,cdp2mcif_wr_req_ready
  ,cdp2mcif_wr_req_pd
  ,cdp_rdma2csb_resp_valid
  ,cdp_rdma2csb_resp_pd
  ,csb2cdp_rdma_req_pvld
  ,csb2cdp_rdma_req_prdy
  ,csb2cdp_rdma_req_pd
  ,csb2cdp_req_pvld
  ,csb2cdp_req_prdy
  ,csb2cdp_req_pd
  ,mcif2cdp_rd_rsp_valid
  ,mcif2cdp_rd_rsp_ready
  ,mcif2cdp_rd_rsp_pd
  ,mcif2cdp_wr_rsp_complete
  ,pwrbus_ram_pd
  );
input         dla_clk_ovr_on_sync;
input         global_clk_ovr_on_sync;
input         tmc2slcg_disable_clock_gating;
input         nvdla_core_clk;
input         nvdla_core_rstn;
output        cdp2csb_resp_valid;
output [33:0] cdp2csb_resp_pd;
output [1:0]  cdp2glb_done_intr_pd;
output        cdp2mcif_rd_cdt_lat_fifo_pop;
output        cdp2mcif_rd_req_valid;
input         cdp2mcif_rd_req_ready;
output [47-1:0] cdp2mcif_rd_req_pd;
output        cdp2mcif_wr_req_valid;
input         cdp2mcif_wr_req_ready;
output [66-1:0] cdp2mcif_wr_req_pd;
output        cdp_rdma2csb_resp_valid;
output [33:0] cdp_rdma2csb_resp_pd;
input         csb2cdp_rdma_req_pvld;
output        csb2cdp_rdma_req_prdy;
input  [62:0] csb2cdp_rdma_req_pd;
input         csb2cdp_req_pvld;
output        csb2cdp_req_prdy;
input  [62:0] csb2cdp_req_pd;
input         mcif2cdp_rd_rsp_valid;
output        mcif2cdp_rd_rsp_ready;
input  [65-1:0] mcif2cdp_rd_rsp_pd;
input         mcif2cdp_wr_rsp_complete;
input  [31:0] pwrbus_ram_pd;

// DMA and interrupt tie-off
assign cdp2glb_done_intr_pd         = 2'b00;
assign cdp2mcif_rd_cdt_lat_fifo_pop = 1'b0;
assign cdp2mcif_rd_req_valid        = 1'b0;
assign cdp2mcif_rd_req_pd           = {47{1'b0}};
assign cdp2mcif_wr_req_valid        = 1'b0;
assign cdp2mcif_wr_req_pd           = {66{1'b0}};
assign mcif2cdp_rd_rsp_ready        = 1'b1;

// CSB responders
NV_NVDLA_csb_stub u_csb_cdp (
   .nvdla_core_clk  (nvdla_core_clk)
  ,.nvdla_core_rstn (nvdla_core_rstn)
  ,.req_pvld        (csb2cdp_req_pvld)
  ,.req_prdy        (csb2cdp_req_prdy)
  ,.req_pd          (csb2cdp_req_pd)
  ,.resp_valid      (cdp2csb_resp_valid)
  ,.resp_pd         (cdp2csb_resp_pd)
  );
NV_NVDLA_csb_stub u_csb_cdp_rdma (
   .nvdla_core_clk  (nvdla_core_clk)
  ,.nvdla_core_rstn (nvdla_core_rstn)
  ,.req_pvld        (csb2cdp_rdma_req_pvld)
  ,.req_prdy        (csb2cdp_rdma_req_prdy)
  ,.req_pd          (csb2cdp_rdma_req_pd)
  ,.resp_valid      (cdp_rdma2csb_resp_valid)
  ,.resp_pd         (cdp_rdma2csb_resp_pd)
  );
endmodule
