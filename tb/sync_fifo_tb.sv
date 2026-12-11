`timescale 1ns/1ps
// -----------------------------------------------------------------------------
// sync_fifo_tb.sv : self-checking directed + random testbench.
//   Cycle-accurate queue model; outputs are checked every cycle.
//   Coverage lives in sync_fifo_cov.sv, assertions in sync_fifo_sva.sv (both bound into the DUT).
// -----------------------------------------------------------------------------
module sync_fifo_tb;
  localparam int DW    = 8;
  localparam int DEPTH = 16;

  logic              clk = 1'b0;
  logic              rst_n = 1'b0;
  logic              wr_en = 1'b0, rd_en = 1'b0;
  logic [DW-1:0]     wr_data = '0;
  logic [DW-1:0]     rd_data;
  logic              full, empty;
  logic [$clog2(DEPTH):0] count;

  sync_fifo_rtl #(.DATA_WIDTH(DW), .DEPTH(DEPTH)) dut (.*);

  always #5 clk = ~clk;

  // ---------------- reference model + bookkeeping
  logic [DW-1:0] q[$];
  int errors = 0, checks = 0;
  int wr_blocked = 0, rd_blocked = 0, max_fill = 0;


  task automatic check_outputs(input string tag);
    checks++;
    if (empty !== (q.size() == 0)) begin
      errors++; if (errors <= 20) $error("[%0t] %s: empty=%b expected=%b", $time, tag, empty, (q.size() == 0));
    end
    if (full !== (q.size() == DEPTH)) begin
      errors++; if (errors <= 20) $error("[%0t] %s: full=%b expected=%b", $time, tag, full, (q.size() == DEPTH));
    end
    if (count !== q.size()) begin
      errors++; if (errors <= 20) $error("[%0t] %s: count=%0d expected=%0d", $time, tag, count, q.size());
    end
    if (q.size() > 0) begin
      if (rd_data !== q[0]) begin
        errors++; if (errors <= 20) $error("[%0t] %s: rd_data=0x%02h expected=0x%02h", $time, tag, rd_data, q[0]);
      end
    end else if (rd_data !== '0) begin
      errors++; if (errors <= 20) $error("[%0t] %s: rd_data=0x%02h expected 0 while empty", $time, tag, rd_data);
    end
  endtask

  // One clock cycle. Called right after a negedge; inputs applied at the negedge,
  // outputs checked before the posedge, model updated after it.
  task automatic step(input bit wr, input bit rd, input logic [DW-1:0] d);
    bit do_wr, do_rd;
    wr_en = wr; rd_en = rd; wr_data = d;
    #1;
    check_outputs("pre-edge");
    do_wr = wr && (q.size() < DEPTH);
    do_rd = rd && (q.size() > 0);
    if (wr && !do_wr) wr_blocked++;
    if (rd && !do_rd) rd_blocked++;
    @(posedge clk);
    if (do_rd) void'(q.pop_front());
    if (do_wr) q.push_back(d);
    if (q.size() > max_fill) max_fill = q.size();
    @(negedge clk);
  endtask

  task automatic do_reset();
    rst_n = 1'b0; wr_en = 1'b0; rd_en = 1'b0;
    repeat (3) @(negedge clk);
    q.delete();
    rst_n = 1'b1;
    @(negedge clk);
    #1 check_outputs("after-reset");
  endtask

  task automatic push(input logic [DW-1:0] d); step(1'b1, 1'b0, d);  endtask
  task automatic pop();                        step(1'b0, 1'b1, '0);  endtask
  task automatic idle();                       step(1'b0, 1'b0, '0);  endtask

  initial begin
    
    @(negedge clk);

    $display("[FIFO_TB] 1. reset");
    do_reset();
    if (!(empty && !full && count == 0)) begin errors++; if (errors <= 20) $error("flags wrong after reset"); end

    $display("[FIFO_TB] 2. fill to full, then overflow attempts");
    for (int i = 0; i < DEPTH; i++) push(8'(i + 1));
    check_outputs("full");
    repeat (3) push(8'hEE);                 // must be ignored

    $display("[FIFO_TB] 3. drain to empty (order check), then underflow attempts");
    for (int i = 0; i < DEPTH; i++) pop();
    repeat (3) pop();                       // must be ignored

    $display("[FIFO_TB] 4. simultaneous read+write at empty / mid / full");
    step(1'b1, 1'b1, 8'hA1);                // empty: only the write happens
    for (int i = 0; i < 5; i++) step(1'b1, 1'b1, 8'(8'hB0 + i));   // mid: level stays
    while (q.size() < DEPTH) push(8'hCC);
    step(1'b1, 1'b1, 8'hDD);                // full: only the read happens
    while (q.size() > 0) pop();

    $display("[FIFO_TB] 5. pointer wrap-around (many fill/drain cycles)");
    for (int r = 0; r < 5; r++) begin
      for (int i = 0; i < DEPTH - 3; i++) push($urandom_range(255, 0));
      for (int i = 0; i < DEPTH - 3; i++) pop();
    end

    $display("[FIFO_TB] 6. reset in the middle of operation");
    for (int i = 0; i < 7; i++) push(8'(i));
    do_reset();

    $display("[FIFO_TB] 7. random traffic (write-heavy / read-heavy / balanced)");
    for (int phase = 0; phase < 3; phase++) begin
      int wp, rp;
      wp = (phase == 0) ? 80 : (phase == 1) ? 20 : 50;
      rp = (phase == 0) ? 20 : (phase == 1) ? 80 : 50;
      repeat (4000)
        step(($urandom_range(99, 0) < wp), ($urandom_range(99, 0) < rp), $urandom_range(255, 0));
    end
    idle();

    $display("--------------------------------------------------");
    $display("[FIFO_TB] checks=%0d errors=%0d max_fill=%0d wr_blocked=%0d rd_blocked=%0d",
             checks, errors, max_fill, wr_blocked, rd_blocked);
    $display("[FIFO_TB] ==> %s", (errors == 0 && max_fill == DEPTH && wr_blocked > 0 && rd_blocked > 0)
                                     ? "TEST PASSED" : "TEST FAILED");
    $display("--------------------------------------------------");
    $finish;
  end
endmodule
