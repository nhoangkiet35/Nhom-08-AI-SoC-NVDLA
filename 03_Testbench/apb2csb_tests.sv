// ============================================================
// Project      : NVDLA APB2CSB UVM Verification
// Group        : Group 08
// File         : apb2csb_tests.sv
// Description  : Tests T01 to T07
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
// apb2csb_tests.sv - T01..T07. Select with +UVM_TESTNAME=<name>
// ----------------------------------------------------------------- base test
class apb2csb_base_test extends uvm_test;
  `uvm_component_utils(apb2csb_base_test)

  apb2csb_env        env;
  apb2csb_cfg        cfg;
  virtual apb2csb_if vif;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  // derived tests override this to set the responder knobs
  virtual function void configure();
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    cfg = apb2csb_cfg::type_id::create("cfg");
    configure();
    uvm_config_db#(apb2csb_cfg)::set(this, "env*", "cfg", cfg);
    env = apb2csb_env::type_id::create("env", this);
    if (!uvm_config_db#(virtual apb2csb_if)::get(this, "", "vif", vif))
      `uvm_fatal("NOVIF", "test: virtual interface not set")
  endfunction

  function void end_of_elaboration_phase(uvm_phase phase);
    `uvm_info("CFG", cfg.convert2string(), UVM_LOW)
  endfunction

  task cycles(int unsigned n);
    repeat (n) @(vif.mon_cb);
  endtask

  // wait for the power-up reset (done by tb_top) to finish
  task wait_reset_done();
    while (vif.prstn !== 1'b1) @(vif.mon_cb);
    cycles(2);
  endtask

  task drain();
    cycles(30);
  endtask

  function void report_phase(uvm_phase phase);
    uvm_report_server rs = uvm_report_server::get_server();
    super.report_phase(phase);
    if (rs.get_severity_count(UVM_ERROR) + rs.get_severity_count(UVM_FATAL) == 0)
      `uvm_info("RESULT", $sformatf("%s: TEST PASSED", get_type_name()), UVM_NONE)
    else
      `uvm_info("RESULT", $sformatf("%s: TEST FAILED", get_type_name()), UVM_NONE)
  endfunction
endclass

// --------------------------------------------------------- T01: smoke test
class apb2csb_basic_test extends apb2csb_base_test;
  `uvm_component_utils(apb2csb_basic_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void configure();
    cfg.ready_pct  = 100;
    cfg.rd_lat_min = 1;
    cfg.rd_lat_max = 1;
  endfunction

  task run_phase(uvm_phase phase);
    apb2csb_basic_seq seq = apb2csb_basic_seq::type_id::create("seq");
    phase.raise_objection(this);
    wait_reset_done();
    seq.start(env.apb_agt.sqr);
    drain();
    phase.drop_objection(this);
  endtask
endclass

// ------------------------------------------------------- T02: random traffic
class apb2csb_rand_test extends apb2csb_base_test;
  `uvm_component_utils(apb2csb_rand_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void configure();
    cfg.ready_pct  = 70;
    cfg.rd_lat_min = 1;
    cfg.rd_lat_max = 4;
  endfunction

  task run_phase(uvm_phase phase);
    apb2csb_rand_seq seq = apb2csb_rand_seq::type_id::create("seq");
    phase.raise_objection(this);
    wait_reset_done();
    seq.n = 300;
    seq.start(env.apb_agt.sqr);
    drain();
    phase.drop_objection(this);
  endtask
endclass

// ----------------------------------------------------------- T03: corner cases
class apb2csb_corner_test extends apb2csb_base_test;
  `uvm_component_utils(apb2csb_corner_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void configure();
    cfg.ready_pct  = 20;
    cfg.rd_lat_min = 1;
    cfg.rd_lat_max = 12;
  endfunction

  task run_phase(uvm_phase phase);
    apb2csb_corner_seq seq = apb2csb_corner_seq::type_id::create("seq");
    phase.raise_objection(this);
    wait_reset_done();
    seq.start(env.apb_agt.sqr);
    drain();
    phase.drop_objection(this);
  endtask
endclass

// ------------------------------------------------------------------ T04: reset
class apb2csb_reset_test extends apb2csb_base_test;
  `uvm_component_utils(apb2csb_reset_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void configure();
    cfg.ready_pct  = 100;
    cfg.rd_lat_min = 1;
    cfg.rd_lat_max = 1;
  endfunction

  // rerun the T01 scenario after a reset
  task recover();
    apb2csb_basic_seq s = apb2csb_basic_seq::type_id::create("rec");
    s.start(env.apb_agt.sqr);
    cycles(5);
  endtask

  task reset_scenarios();
    apb2csb_one_seq one;

    // A) reset while idle
    cycles(5);
    vif.apply_reset(3);
    cycles(3);
    recover();

    // B) reset in the middle of a write ACCESS (ready never comes)
    cfg.ready_pct = 0;
    cfg.wd_en     = 0;
    cycles(3);
    one = apb2csb_one_seq::type_id::create("one_wr");
    one.is_write = 1;
    fork
      one.start(env.apb_agt.sqr);
      begin
        do @(vif.mon_cb); while (!(vif.mon_cb.psel && vif.mon_cb.penable && vif.mon_cb.pwrite));
        cycles(2);
        vif.apply_reset(2);
      end
    join
    cfg.ready_pct = 100;
    cfg.wd_en     = 1;
    cycles(3);
    recover();

    // C) reset while waiting for read data (slow read)
    cfg.rd_lat_min = 8;
    cfg.rd_lat_max = 12;
    cycles(3);
    one = apb2csb_one_seq::type_id::create("one_rd");
    one.is_write = 0;
    fork
      one.start(env.apb_agt.sqr);
      begin
        do @(vif.mon_cb); while (!vif.rd_pending);
        cycles(2);
        vif.apply_reset(2);
      end
    join
    cycles(3);
    recover();
  endtask

  // random-timing resets: each iteration starts a few random transfers and
  // fires a reset 0..25 cycles later, with random ready / latency knobs
  task rand_reset(int unsigned iters);
    int rdy_tab[4] = '{100, 50, 20, 0};
    repeat (iters) begin
      apb2csb_rand_seq rs = apb2csb_rand_seq::type_id::create("rr");
      int unsigned dly = $urandom_range(0, 25);
      int unsigned wid = $urandom_range(1, 3);
      cfg.ready_pct  = rdy_tab[$urandom_range(0, 3)];
      cfg.rd_lat_min = $urandom_range(1, 4);
      cfg.rd_lat_max = cfg.rd_lat_min + $urandom_range(0, 8);
      rs.n = $urandom_range(1, 4);
      fork
        rs.start(env.apb_agt.sqr);
        begin
          cycles(dly);
          vif.apply_reset(wid);
          cfg.ready_pct = 100;   // transfers left in the sequence must be able to finish
        end
      join
      cfg.ready_pct = 100;
      cycles(4);
      if ($urandom_range(0, 3) == 0) recover();   // check the DUT still works
    end
    cfg.ready_pct  = 100;
    cfg.rd_lat_min = 1;
    cfg.rd_lat_max = 1;
    cycles(3);
    recover();
  endtask

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    wait_reset_done();
    reset_scenarios();
    drain();
    phase.drop_objection(this);
  endtask
endclass

// ------------------------------------------------------- T05: full speed b2b
class apb2csb_b2b_fast_test extends apb2csb_base_test;
  `uvm_component_utils(apb2csb_b2b_fast_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void configure();
    cfg.ready_pct  = 100;
    cfg.rd_lat_min = 1;
    cfg.rd_lat_max = 1;
  endfunction

  task run_phase(uvm_phase phase);
    apb2csb_b2b_seq seq = apb2csb_b2b_seq::type_id::create("seq");
    phase.raise_objection(this);
    wait_reset_done();
    seq.pairs = 100;
    seq.start(env.apb_agt.sqr);
    drain();
    phase.drop_objection(this);
  endtask
endclass

// ------------------------------------------------------ T06: very slow NVDLA
class apb2csb_slow_test extends apb2csb_base_test;
  `uvm_component_utils(apb2csb_slow_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void configure();
    cfg.ready_pct  = 20;
    cfg.rd_lat_min = 20;
    cfg.rd_lat_max = 30;
  endfunction

  task run_phase(uvm_phase phase);
    apb2csb_rand_seq seq = apb2csb_rand_seq::type_id::create("seq");
    phase.raise_objection(this);
    wait_reset_done();
    seq.n = 50;
    seq.start(env.apb_agt.sqr);
    drain();
    phase.drop_objection(this);
  endtask
endclass

// ------------------------------------------- T07 (optional): read latency 0
// Characterization only. NVDLA answers in the cycle the request is accepted;
// the second read is expected to hang (ISSUE-A01). Not part of regression.
class apb2csb_lat0_test extends apb2csb_base_test;
  `uvm_component_utils(apb2csb_lat0_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  function void configure();
    cfg.ready_pct = 100;
    cfg.wd_en     = 0;
  endfunction

  task run_phase(uvm_phase phase);
    apb2csb_two_reads_seq seq = apb2csb_two_reads_seq::type_id::create("seq");
    bit done = 0;
    phase.raise_objection(this);
    wait_reset_done();
    vif.lat0_en = 1'b1;
    fork
      begin
        seq.start(env.apb_agt.sqr);
        done = 1;
      end
      cycles(200);
    join_any
    disable fork;
    if (done)
      `uvm_info("T07", "no hang observed with read latency 0", UVM_NONE)
    else
      `uvm_warning("T07", "HANG observed: second read never completes with read latency 0 (ISSUE-A01)")
    phase.drop_objection(this);
  endtask
endclass

// ------------------------------------- ALL: T01..T06 in ONE simulation
// For union coverage when no IMC is available (EDA Playground).
// Runs T01, T03, T02, T05, T06 and the T04 reset scenarios back to back,
// changing the responder knobs between phases. T07 is excluded (it hangs by design).
class apb2csb_all_test extends apb2csb_reset_test;
  `uvm_component_utils(apb2csb_all_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  // multiplier for the number of transfers / resets; +ALL_SCALE=<n> overrides it
  virtual function int unsigned default_scale(); return 1; endfunction

  task knobs(int rdy, int lmin, int lmax);
    cfg.ready_pct  = rdy;
    cfg.rd_lat_min = lmin;
    cfg.rd_lat_max = lmax;
    cycles(3);
  endtask

  task run_phase(uvm_phase phase);
    int unsigned sc = default_scale();
    apb2csb_basic_seq  bs = apb2csb_basic_seq::type_id::create("bs");
    apb2csb_corner_seq cs = apb2csb_corner_seq::type_id::create("cs");
    apb2csb_rand_seq   rs = apb2csb_rand_seq::type_id::create("rs");
    apb2csb_b2b_seq    xs = apb2csb_b2b_seq::type_id::create("xs");
    apb2csb_rand_seq   ss = apb2csb_rand_seq::type_id::create("ss");
    void'($value$plusargs("ALL_SCALE=%d", sc));
    if (sc < 1) sc = 1;
    `uvm_info("ALL", $sformatf("scale=%0d (rand=%0d b2b=%0d slow=%0d rand_reset=%0d)",
              sc, 300*sc, 100*sc, 50*sc, 20*sc), UVM_LOW)
    phase.raise_objection(this);
    wait_reset_done();
    knobs(100, 1, 1);   bs.start(env.apb_agt.sqr);  drain();   // T01
    knobs(20, 1, 12);   cs.start(env.apb_agt.sqr);  drain();   // T03
    knobs(70, 1, 4);    rs.n = 300*sc; rs.start(env.apb_agt.sqr);  drain();   // T02
    knobs(100, 1, 1);   xs.pairs = 100*sc; xs.start(env.apb_agt.sqr); drain(); // T05
    knobs(20, 20, 30);  ss.n = 50*sc;  ss.start(env.apb_agt.sqr);  drain();   // T06
    knobs(100, 1, 1);   reset_scenarios();          drain();   // T04
    rand_reset(20*sc);                              drain();   // T04b
    phase.drop_objection(this);
  endtask
endclass

// ---------------------- ALL x10: same flow with 10x more transfers and resets
class apb2csb_all_big_test extends apb2csb_all_test;
  `uvm_component_utils(apb2csb_all_big_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction
  virtual function int unsigned default_scale(); return 10; endfunction
endclass

// ------------------------------------ T04b: random-timing resets (multi-seed)
class apb2csb_rand_reset_test extends apb2csb_reset_test;
  `uvm_component_utils(apb2csb_rand_reset_test)
  function new(string name, uvm_component parent); super.new(name, parent); endfunction

  task run_phase(uvm_phase phase);
    phase.raise_objection(this);
    wait_reset_done();
    rand_reset(60);
    drain();
    phase.drop_objection(this);
  endtask
endclass