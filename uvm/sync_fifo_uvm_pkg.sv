`timescale 1ns/1ps
`include "uvm_macros.svh"
// -----------------------------------------------------------------------------
// fifo_uvm_pkg.sv : complete UVM environment for sync_fifo
//   One transaction = one clock cycle (wr_en, rd_en, wr_data).
//   The monitor samples every cycle; the scoreboard keeps a queue model.
//   (functional coverage is in tb/fifo_cov.sv, bound into the DUT)
// -----------------------------------------------------------------------------
package sync_fifo_uvm_pkg;
  import uvm_pkg::*;

  localparam int FIFO_DEPTH = 16;

  // ---------------------------------------------------------------- item
  class fifo_item extends uvm_sequence_item;
    rand bit       wr_en;
    rand bit       rd_en;
    rand bit [7:0] wr_data;
    // observed by the monitor (state *before* the clock edge that applies the inputs)
    bit       rst_n;
    bit [7:0] rd_data;
    bit       full, empty;
    bit [4:0] count;

    `uvm_object_utils(fifo_item)

    function new(string name = "fifo_item");
      super.new(name);
    endfunction

    function string convert2string();
      return $sformatf("wr=%b rd=%b wdata=0x%02h | rdata=0x%02h full=%b empty=%b count=%0d",
                       wr_en, rd_en, wr_data, rd_data, full, empty, count);
    endfunction
  endclass

  // ---------------------------------------------------------- sequences
  class fifo_fill_drain_seq extends uvm_sequence #(fifo_item);
    `uvm_object_utils(fifo_fill_drain_seq)
    function new(string name = "fifo_fill_drain_seq");
      super.new(name);
    endfunction

    task body();
      fifo_item it;
      // write DEPTH+4 times (last 4 hit the full condition)
      repeat (FIFO_DEPTH + 4) begin
        it = fifo_item::type_id::create("it");
        start_item(it);
        if (!it.randomize() with { wr_en == 1; rd_en == 0; }) `uvm_fatal("RAND", "fail")
        finish_item(it);
      end
      // read DEPTH+4 times (last 4 hit the empty condition)
      repeat (FIFO_DEPTH + 4) begin
        it = fifo_item::type_id::create("it");
        start_item(it);
        if (!it.randomize() with { wr_en == 0; rd_en == 1; }) `uvm_fatal("RAND", "fail")
        finish_item(it);
      end
    endtask
  endclass

  class fifo_rand_seq extends uvm_sequence #(fifo_item);
    int unsigned num_items = 500;
    int unsigned wr_pct    = 50;     // probability (%) that wr_en = 1
    int unsigned rd_pct    = 50;     // probability (%) that rd_en = 1
    `uvm_object_utils(fifo_rand_seq)
    function new(string name = "fifo_rand_seq");
      super.new(name);
    endfunction

    task body();
      fifo_item it;
      repeat (num_items) begin
        it = fifo_item::type_id::create("it");
        start_item(it);
        if (!it.randomize() with { wr_en dist {1 := wr_pct, 0 := (100 - wr_pct)};
                                   rd_en dist {1 := rd_pct, 0 := (100 - rd_pct)}; })
          `uvm_fatal("RAND", "randomization failed")
        finish_item(it);
      end
    endtask
  endclass

  // ------------------------------------------------------------- driver
  class fifo_driver extends uvm_driver #(fifo_item);
    `uvm_component_utils(fifo_driver)
    virtual sync_fifo_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db #(virtual sync_fifo_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "virtual interface not set for driver")
    endfunction

    task run_phase(uvm_phase phase);
      wait (vif.rst_n === 1'b1);           // do not drive stimulus during reset
      @(vif.drv_cb);
      forever begin
        seq_item_port.try_next_item(req);
        if (req == null) begin             // nothing to do: idle cycle
          vif.drv_cb.wr_en <= 1'b0;
          vif.drv_cb.rd_en <= 1'b0;
          @(vif.drv_cb);
        end else begin
          vif.drv_cb.wr_en   <= req.wr_en;
          vif.drv_cb.rd_en   <= req.rd_en;
          vif.drv_cb.wr_data <= req.wr_data;
          @(vif.drv_cb);
          seq_item_port.item_done();
        end
      end
    endtask
  endclass

  // ------------------------------------------------------------ monitor
  class fifo_monitor extends uvm_monitor;
    `uvm_component_utils(fifo_monitor)
    virtual sync_fifo_if vif;
    uvm_analysis_port #(fifo_item) ap;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      ap = new("ap", this);
      if (!uvm_config_db #(virtual sync_fifo_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "virtual interface not set for monitor")
    endfunction

    task run_phase(uvm_phase phase);
      fifo_item it;
      forever begin
        @(vif.mon_cb);
        it = fifo_item::type_id::create("mon_item");
        it.rst_n   = vif.mon_cb.rst_n;
        it.wr_en   = vif.mon_cb.wr_en;
        it.rd_en   = vif.mon_cb.rd_en;
        it.wr_data = vif.mon_cb.wr_data;
        it.rd_data = vif.mon_cb.rd_data;
        it.full    = vif.mon_cb.full;
        it.empty   = vif.mon_cb.empty;
        it.count   = vif.mon_cb.count;
        ap.write(it);
      end
    endtask
  endclass

  // --------------------------------------------------------- scoreboard
  class fifo_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(fifo_scoreboard)
    uvm_analysis_imp #(fifo_item, fifo_scoreboard) imp;

    bit [7:0]    q[$];
    int unsigned cycles = 0, errors = 0;
    int unsigned wr_done = 0, rd_done = 0, wr_blocked = 0, rd_blocked = 0;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      imp = new("imp", this);
    endfunction

    function void write(fifo_item t);
      bit do_wr, do_rd;

      if (!t.rst_n) begin                  // reset: flush the model, nothing to check
        q.delete();
        return;
      end

      cycles++;
      // 1) outputs seen before this edge must match the model state
      if (t.empty !== (q.size() == 0)) begin
        errors++; if (errors <= 10) `uvm_error("SCB", $sformatf("empty=%b expected=%b", t.empty, (q.size() == 0)))
      end
      if (t.full !== (q.size() == FIFO_DEPTH)) begin
        errors++; if (errors <= 10) `uvm_error("SCB", $sformatf("full=%b expected=%b", t.full, (q.size() == FIFO_DEPTH)))
      end
      if (t.count !== q.size()) begin
        errors++; if (errors <= 10) `uvm_error("SCB", $sformatf("count=%0d expected=%0d", t.count, q.size()))
      end
      if (q.size() > 0) begin
        if (t.rd_data !== q[0]) begin
          errors++; if (errors <= 10) `uvm_error("SCB", $sformatf("rd_data=0x%02h expected=0x%02h", t.rd_data, q[0]))
        end
      end else if (t.rd_data !== 8'h00) begin
        errors++; if (errors <= 10) `uvm_error("SCB", $sformatf("rd_data=0x%02h expected 0 while empty", t.rd_data))
      end

      // 2) update the model with this cycle's operation (decide both first)
      do_wr = t.wr_en && (q.size() < FIFO_DEPTH);
      do_rd = t.rd_en && (q.size() > 0);
      if (t.wr_en && !do_wr) wr_blocked++;
      if (t.rd_en && !do_rd) rd_blocked++;
      if (do_rd) begin void'(q.pop_front()); rd_done++; end
      if (do_wr) begin q.push_back(t.wr_data); wr_done++; end
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("cycles=%0d writes=%0d reads=%0d blocked_writes=%0d blocked_reads=%0d errors=%0d",
                                 cycles, wr_done, rd_done, wr_blocked, rd_blocked, errors), UVM_NONE)
      if (errors == 0 && cycles > 0)
        `uvm_info("SCB", "*** FIFO TEST PASSED ***", UVM_NONE)
      else
        `uvm_error("SCB", "*** FIFO TEST FAILED ***")
    endfunction
  endclass

  // -------------------------------------------------------------- agent
  class fifo_agent extends uvm_agent;
    `uvm_component_utils(fifo_agent)
    fifo_driver                 drv;
    fifo_monitor                mon;
    uvm_sequencer #(fifo_item)  sqr;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      drv = fifo_driver::type_id::create("drv", this);
      mon = fifo_monitor::type_id::create("mon", this);
      sqr = uvm_sequencer #(fifo_item)::type_id::create("sqr", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass

  // ---------------------------------------------------------------- env
  class fifo_env extends uvm_env;
    `uvm_component_utils(fifo_env)
    fifo_agent      agent;
    fifo_scoreboard scb;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agent = fifo_agent::type_id::create("agent", this);
      scb   = fifo_scoreboard::type_id::create("scb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agent.mon.ap.connect(scb.imp);
    endfunction
  endclass

  // -------------------------------------------------------------- tests
  class fifo_base_test extends uvm_test;
    `uvm_component_utils(fifo_base_test)
    fifo_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = fifo_env::type_id::create("env", this);
    endfunction
  endclass

  class fifo_fill_drain_test extends fifo_base_test;
    `uvm_component_utils(fifo_fill_drain_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      fifo_fill_drain_seq seq = fifo_fill_drain_seq::type_id::create("seq");
      phase.raise_objection(this);
      seq.start(env.agent.sqr);
      #100ns;
      phase.drop_objection(this);
    endtask
  endclass

  class fifo_rand_test extends fifo_base_test;
    `uvm_component_utils(fifo_rand_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      fifo_fill_drain_seq fd = fifo_fill_drain_seq::type_id::create("fd");
      fifo_rand_seq       wh = fifo_rand_seq::type_id::create("wh");   // write-heavy
      fifo_rand_seq       rh = fifo_rand_seq::type_id::create("rh");   // read-heavy
      fifo_rand_seq       bal = fifo_rand_seq::type_id::create("bal"); // balanced
      phase.raise_objection(this);
      fd.start(env.agent.sqr);
      wh.num_items = 1000; wh.wr_pct = 80; wh.rd_pct = 20; wh.start(env.agent.sqr);
      rh.num_items = 1000; rh.wr_pct = 20; rh.rd_pct = 80; rh.start(env.agent.sqr);
      bal.num_items = 1000; bal.wr_pct = 50; bal.rd_pct = 50; bal.start(env.agent.sqr);
      #100ns;
      phase.drop_objection(this);
    endtask
  endclass

endpackage
