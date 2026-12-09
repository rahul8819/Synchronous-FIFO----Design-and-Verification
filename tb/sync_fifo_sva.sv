`timescale 1ns/1ps
// -----------------------------------------------------------------------------
// sync_fifo_sva.sv : SystemVerilog assertions, bound into sync_fifo (SIMULATION ONLY)
// -----------------------------------------------------------------------------
module fifo_sva #(
  parameter int DATA_WIDTH = 8,
  parameter int DEPTH      = 16
)(
  input logic                    clk,
  input logic                    rst_n,
  input logic                    wr_en,
  input logic                    rd_en,
  input logic [DATA_WIDTH-1:0]   rd_data,
  input logic                    full,
  input logic                    empty,
  input logic [$clog2(DEPTH):0]  count
);

  // Only the first 10 failures are printed; a summary table is printed at the end.
  int unsigned fail_cnt = 0;
  int unsigned fail_n  [string];
  int unsigned cover_n [string];

  function automatic void hit(input string name);
    if (!cover_n.exists(name)) cover_n[name] = 0;
    cover_n[name]++;
  endfunction

  function automatic void fail(input string name, input string msg);
    if (!fail_n.exists(name)) fail_n[name] = 0;
    fail_n[name]++;
    fail_cnt++;
    if (fail_cnt <= 10)
      $error("FIFO_SVA %s failed: %s | full=%b empty=%b count=%0d wr_en=%b rd_en=%b",
             name, msg, full, empty, count, wr_en, rd_en);
  endfunction

  a_not_full_and_empty : assert property (@(posedge clk) disable iff (!rst_n) !(full && empty))
    else fail("a_not_full_and_empty", "full and empty both asserted");

  a_full_count  : assert property (@(posedge clk) disable iff (!rst_n) full  |-> (count == DEPTH))
    else fail("a_full_count", "full but count != DEPTH");

  a_empty_count : assert property (@(posedge clk) disable iff (!rst_n) empty |-> (count == 0))
    else fail("a_empty_count", "empty but count != 0");

  a_count_range : assert property (@(posedge clk) disable iff (!rst_n) (count <= DEPTH))
    else fail("a_count_range", "count out of range");

  a_write_only  : assert property (@(posedge clk) disable iff (!rst_n)
                    (wr_en && !rd_en && !full) |=> (count == $past(count) + 1))
    else fail("a_write_only", "count did not increment on write");

  a_read_only   : assert property (@(posedge clk) disable iff (!rst_n)
                    (rd_en && !wr_en && !empty) |=> (count == $past(count) - 1))
    else fail("a_read_only", "count did not decrement on read");

  a_write_full  : assert property (@(posedge clk) disable iff (!rst_n)
                    (wr_en && !rd_en && full) |=> (count == $past(count)))
    else fail("a_write_full", "write while full changed count");

  a_read_empty  : assert property (@(posedge clk) disable iff (!rst_n)
                    (rd_en && !wr_en && empty) |=> (count == $past(count)))
    else fail("a_read_empty", "read while empty changed count");

  a_rw_same     : assert property (@(posedge clk) disable iff (!rst_n)
                    (wr_en && rd_en && !full && !empty) |=> (count == $past(count)))
    else fail("a_rw_same", "simultaneous read/write changed count");


  a_rw_full     : assert property (@(posedge clk) disable iff (!rst_n)
                    (wr_en && rd_en && full) |=> (count == $past(count) - 1))
    else fail("a_rw_full", "read+write while full: only the read may happen");

  a_rw_empty    : assert property (@(posedge clk) disable iff (!rst_n)
                    (wr_en && rd_en && empty) |=> (count == $past(count) + 1))
    else fail("a_rw_empty", "read+write while empty: only the write may happen");

  a_reset_clears : assert property (@(posedge clk) !rst_n |=> (empty && !full && count == 0))
    else fail("a_reset_clears", "reset did not empty the FIFO");

  a_no_x : assert property (@(posedge clk) disable iff (!rst_n) !$isunknown({full, empty, count}))
    else fail("a_no_x", "X/Z on status flags");

  // the oldest word must not change unless it is read (no corruption, no overwrite when full)
  a_head_stable : assert property (@(posedge clk) disable iff (!rst_n)
                    (!empty && !rd_en) |=> $stable(rd_data))
    else fail("a_head_stable", "head word changed without a read");

  a_empty_data_zero : assert property (@(posedge clk) disable iff (!rst_n) empty |-> (rd_data == '0))
    else fail("a_empty_data_zero", "rd_data non-zero while empty");

  c_wr_when_full   : cover property (@(posedge clk) disable iff (!rst_n) full && wr_en);
  c_rd_when_empty  : cover property (@(posedge clk) disable iff (!rst_n) empty && rd_en);
  c_rw_when_full   : cover property (@(posedge clk) disable iff (!rst_n) full && wr_en && rd_en);
  c_rw_when_empty  : cover property (@(posedge clk) disable iff (!rst_n) empty && wr_en && rd_en);
  c_rw_mid         : cover property (@(posedge clk) disable iff (!rst_n) wr_en && rd_en && !full && !empty);
  c_almost_full_wr : cover property (@(posedge clk) disable iff (!rst_n) (count == DEPTH-1) && wr_en && !rd_en);
  c_almost_empty_rd: cover property (@(posedge clk) disable iff (!rst_n) (count == 1) && rd_en && !wr_en);

  c_full  : cover property (@(posedge clk) disable iff (!rst_n) full);
  c_empty : cover property (@(posedge clk) disable iff (!rst_n) empty);

  // antecedent covers: prove each assertion above was actually exercised
  c_wr_only        : cover property (@(posedge clk) disable iff (!rst_n) wr_en && !rd_en && !full);
  c_rd_only        : cover property (@(posedge clk) disable iff (!rst_n) rd_en && !wr_en && !empty);
  c_wr_full_only   : cover property (@(posedge clk) disable iff (!rst_n) wr_en && !rd_en && full);
  c_rd_empty_only  : cover property (@(posedge clk) disable iff (!rst_n) rd_en && !wr_en && empty);
  c_head_hold      : cover property (@(posedge clk) disable iff (!rst_n) !empty && !rd_en);
  c_reset_seen     : cover property (@(posedge clk) !rst_n);

  // Scenario counters: same conditions as the cover properties above, counted
  // procedurally so the hit table is printed reliably at the end of simulation.
  always @(posedge clk) begin
    if (rst_n === 1'b1) begin
      if (full)                                          hit("c_full");
      if (empty)                                         hit("c_empty");
      if (full  && wr_en)                                hit("c_wr_when_full");
      if (empty && rd_en)                                hit("c_rd_when_empty");
      if (full  && wr_en && rd_en)                       hit("c_rw_when_full");
      if (empty && wr_en && rd_en)                       hit("c_rw_when_empty");
      if (wr_en && rd_en && !full && !empty)             hit("c_rw_mid");
      if (count == DEPTH-1 && wr_en && !rd_en)           hit("c_almost_full_wr");
      if (count == 1 && rd_en && !wr_en)                 hit("c_almost_empty_rd");
      if (wr_en && !rd_en && !full)                      hit("c_wr_only");
      if (rd_en && !wr_en && !empty)                     hit("c_rd_only");
      if (wr_en && !rd_en && full)                       hit("c_wr_full_only");
      if (rd_en && !wr_en && empty)                      hit("c_rd_empty_only");
      if (!empty && !rd_en)                              hit("c_head_hold");
    end else if (rst_n === 1'b0)                         hit("c_reset_seen");
  end

  final begin
    $display("[FIFO_SVA] ---------------- assertion summary ----------------");
    $display("[FIFO_SVA] assertions checked: a_not_full_and_empty a_full_count a_empty_count a_count_range");
    $display("[FIFO_SVA]   a_write_only a_read_only a_write_full a_read_empty a_rw_same a_rw_full a_rw_empty");
    $display("[FIFO_SVA]   a_reset_clears a_no_x a_head_stable a_empty_data_zero");
    if (fail_n.size() == 0) $display("[FIFO_SVA] assertions with failures: none");
    foreach (fail_n[k]) $display("[FIFO_SVA] FAILED %-22s %0d times", k, fail_n[k]);
    $display("[FIFO_SVA] total assertion failures = %0d", fail_cnt);
    $display("[FIFO_SVA] ---------------- scenario (cover) hit counts ----------------");
    foreach (cover_n[k]) $display("[FIFO_SVA] %-22s %10d", k, cover_n[k]);
  end
endmodule

// Attach the checker to every sync_fifo instance without touching the RTL
bind sync_fifo fifo_sva #(.DATA_WIDTH(DATA_WIDTH), .DEPTH(DEPTH)) u_fifo_sva (.*);
