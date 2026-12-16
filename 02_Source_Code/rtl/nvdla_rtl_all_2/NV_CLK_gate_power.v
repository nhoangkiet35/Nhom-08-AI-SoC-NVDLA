// ================================================================
// NVDLA Open Source Project
//
// Copyright(c) 2016 - 2017 NVIDIA Corporation. Licensed under the
// NVDLA Open Hardware License; Check "LICENSE" which comes with
// this distribution for more information.
// ================================================================
// File Name: NV_CLK_gate_power.v
// Bản cho FPGA: đã bỏ nhánh ASIC (cell CKLNQD12) và assertion mô phỏng.
// Clock đi thẳng, không gating, tương đương define VLIB_BYPASS_POWER_CG.
// Bản gốc: src_v01/_tam_bo/IP_ACCELERATOR_nvdla_khong_dung/ban_goc_truoc_khi_sua/
module NV_CLK_gate_power (clk, reset_, clk_en, clk_gated);
input clk, reset_, clk_en;
output clk_gated;
assign clk_gated = clk;
endmodule // NV_CLK_gate
