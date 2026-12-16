// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_coverage.sv
// Description  : Functional coverage collector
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
// apb2csb_coverage.sv - functional coverage sampled from the pins (via the monitors)
`uvm_analysis_imp_decl(_rst)

class apb2csb_coverage extends uvm_subscriber #(apb_item);
  `uvm_component_utils(apb2csb_coverage)

  uvm_analysis_imp_rst #(int, apb2csb_coverage) rst_export;

  // sampled values
  bit          s_write;
  bit [31:0]   s_addr;
  bit [31:0]   s_data;
  int unsigned s_wait;
  int unsigned s_gap;
  rst_kind_e   s_rst;

  // named-bin hit tracking, only used to list the holes in the report
  int unsigned hit[string];
  string       exp_bins[$];

  function string b_unit(bit [5:0] u);
    case (u) 6'd0: return "glb"; 6'd2: return "mcif"; 6'd5: return "cdma";
             6'd7: return "cmac"; 6'd11: return "sdp"; 6'd13: return "pdp";
             default: return "other"; endcase
  endfunction
  function string b_page(bit [17:0] a);
    if (a <= 18'h000FF) return "start";
    if (a >= 18'h01000 && a <= 18'h2FFFF) return "mid";
    if (a >= 18'h3FF00) return "top_pg";
    return "none";
  endfunction
  function string b_wait(int unsigned w); return (w==0) ? "none" : (w<=7) ? "few" : "many"; endfunction
  function string b_gap (int unsigned g); return (g==0) ? "b2b"  : (g<=3) ? "w_short" : "w_long"; endfunction
  function string b_data(bit [31:0] d);   return (d==0) ? "zero" : (d==32'hFFFF_FFFF) ? "ones" : "other"; endfunction

  function void build_exp();
    string dirs[2] = '{"read","write"};
    string us[7]   = '{"glb","mcif","cdma","cmac","sdp","pdp","other"};
    string pg[3]   = '{"start","mid","top_pg"};
    string wt[3]   = '{"none","few","many"};
    string gp[3]   = '{"b2b","w_short","w_long"};
    string dt[3]   = '{"zero","ones","other"};
    foreach (dirs[i]) exp_bins.push_back({"cp_dir.", dirs[i]});
    foreach (us[i])   exp_bins.push_back({"cp_unit.", us[i]});
    foreach (pg[i])   exp_bins.push_back({"cp_page.", pg[i]});
    exp_bins.push_back("cp_hi.zero"); exp_bins.push_back("cp_hi.nonzero");
    exp_bins.push_back("cp_lo.zero"); exp_bins.push_back("cp_lo.nonzero");
    foreach (wt[i]) exp_bins.push_back({"cp_wait.", wt[i]});
    foreach (gp[i]) exp_bins.push_back({"cp_gap.",  gp[i]});
    foreach (dt[i]) exp_bins.push_back({"cp_data.", dt[i]});
    foreach (dirs[i]) foreach (wt[j]) if (!(dirs[i] == "read" && wt[j] == "none")) exp_bins.push_back({"x_dir_wait.", dirs[i], "/", wt[j]});
    foreach (dirs[i]) foreach (gp[j]) exp_bins.push_back({"x_dir_gap.",  dirs[i], "/", gp[j]});
  endfunction

  function void track(bit w, bit [31:0] a, bit [31:0] d, int unsigned wc, int unsigned g);
    string dn = w ? "write" : "read";
    hit[{"cp_dir.", dn}]++;
    hit[{"cp_unit.", b_unit(a[17:12])}]++;
    hit[{"cp_page.", b_page(a[17:0])}]++;
    hit[(a[31:18] != 0) ? "cp_hi.nonzero" : "cp_hi.zero"]++;
    hit[(a[1:0]   != 0) ? "cp_lo.nonzero" : "cp_lo.zero"]++;
    hit[{"cp_wait.", b_wait(wc)}]++;
    hit[{"cp_gap.",  b_gap(g)}]++;
    hit[{"cp_data.", b_data(d)}]++;
    hit[{"x_dir_wait.", dn, "/", b_wait(wc)}]++;
    hit[{"x_dir_gap.",  dn, "/", b_gap(g)}]++;
  endfunction

  covergroup cg_xfer;
    cp_dir : coverpoint s_write { bins read = {0}; bins write = {1}; }

    cp_unit : coverpoint s_addr[17:12] {
      bins glb  = {6'd0};
      bins mcif = {6'd2};
      bins cdma = {6'd5};
      bins cmac = {6'd7};
      bins sdp  = {6'd11};
      bins pdp  = {6'd13};
      bins other = default;
    }

    cp_page : coverpoint s_addr[17:0] {
      bins start = {[18'h00000:18'h000FF]};
      bins mid   = {[18'h01000:18'h2FFFF]};
      bins top_pg = {[18'h3FF00:18'h3FFFF]};
    }
    cp_hi : coverpoint (s_addr[31:18] != 0) { bins zero = {0}; bins nonzero = {1}; }
    cp_lo : coverpoint (s_addr[1:0]   != 0) { bins zero = {0}; bins nonzero = {1}; }

    cp_wait : coverpoint s_wait {
      bins none = {0};
      bins few  = {[1:7]};
      bins many = {[8:$]};
    }
    cp_gap : coverpoint s_gap {
      bins b2b   = {0};
      bins w_short = {[1:3]};
      bins w_long = {[4:$]};
    }
    cp_data : coverpoint s_data {
      bins zero  = {32'h0};
      bins ones  = {32'hFFFF_FFFF};
      bins other = default;
    }

    x_dir_wait : cross cp_dir, cp_wait {
      // a read needs the NVDLA data, so with read latency >= 1 it always waits;
      // read-without-wait only exists with latency 0 (ISSUE-A01, see T07)
      ignore_bins rd_no_wait = binsof(cp_dir.read) && binsof(cp_wait.none);
    }
    x_dir_gap  : cross cp_dir, cp_gap;
  endgroup

  covergroup cg_reset;
    cp_kind : coverpoint s_rst {
      bins idle      = {RST_IDLE};
      bins in_write  = {RST_WR};
      bins in_read   = {RST_RD};
      bins in_setup  = {RST_SETUP};
    }
  endgroup

  function new(string name, uvm_component parent);
    super.new(name, parent);
    cg_xfer  = new();
    cg_reset = new();
    build_exp();
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    rst_export = new("rst_export", this);
  endfunction

  // from the APB monitor: one completed transfer
  function void write(apb_item t);
    s_write = t.write;
    s_addr  = t.addr;
    s_data  = t.write ? t.data : t.rdata;
    s_wait  = t.wait_cycles;
    s_gap   = t.gap;
    cg_xfer.sample();
    track(s_write, s_addr, s_data, s_wait, s_gap);
  endfunction

  // from the APB monitor: a reset and its kind
  function void write_rst(int k);
    s_rst = rst_kind_e'(k);
    cg_reset.sample();
  endfunction

  function void report_phase(uvm_phase phase);
    super.report_phase(phase);
    `uvm_info("COV", $sformatf("cg_xfer=%0.1f%% cg_reset=%0.1f%%",
                               cg_xfer.get_inst_coverage(), cg_reset.get_inst_coverage()), UVM_LOW)
    `uvm_info("COVP", $sformatf("per-coverpoint: dir=%0.1f unit=%0.1f page=%0.1f hi=%0.1f lo=%0.1f wait=%0.1f gap=%0.1f data=%0.1f x_wait=%0.1f x_gap=%0.1f",
      cg_xfer.cp_dir.get_inst_coverage(), cg_xfer.cp_unit.get_inst_coverage(), cg_xfer.cp_page.get_inst_coverage(),
      cg_xfer.cp_hi.get_inst_coverage(), cg_xfer.cp_lo.get_inst_coverage(), cg_xfer.cp_wait.get_inst_coverage(),
      cg_xfer.cp_gap.get_inst_coverage(), cg_xfer.cp_data.get_inst_coverage(),
      cg_xfer.x_dir_wait.get_inst_coverage(), cg_xfer.x_dir_gap.get_inst_coverage()), UVM_LOW)
    foreach (exp_bins[i])
      if (!hit.exists(exp_bins[i]))
        `uvm_info("COVM", $sformatf("MISSING bin: %s", exp_bins[i]), UVM_LOW)
  endfunction
endclass