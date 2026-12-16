// apb2csb_cfg.sv - knobs shared by driver, responder and tests
class apb2csb_cfg extends uvm_object;
  `uvm_object_utils(apb2csb_cfg)

  // Fake NVDLA (CSB responder) knobs
  int unsigned ready_pct   = 100;  // probability (%) that csb2nvdla_ready = 1 in a cycle
  int unsigned rd_lat_min  = 1;    // read latency in cycles (>= 1, see R10)
  int unsigned rd_lat_max  = 1;

  // Watchdog (check C10), applied by the APB driver
  bit          wd_en       = 1;
  int unsigned wd_limit    = 2000; // max wait cycles for pready

  function new(string name = "apb2csb_cfg");
    super.new(name);
  endfunction

  function string convert2string();
    return $sformatf("ready_pct=%0d rd_lat=%0d..%0d wd_en=%0b wd_limit=%0d",
                     ready_pct, rd_lat_min, rd_lat_max, wd_en, wd_limit);
  endfunction
endclass
