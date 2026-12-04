`timescale 1ns/1ps
// -----------------------------------------------------------------------------
// sync_fifo_sva.sv : SystemVerilog assertions, bound into sync_fifo (SIMULATION ONLY)
// -----------------------------------------------------------------------------
module sync_fifo_sva #(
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

  a_not_full_and_empty : assert property (@(posedge clk) disable iff (!rst_n) !(full && empty))
    else $error("SVA: full and empty both asserted");

  a_full_count  : assert property (@(posedge clk) disable iff (!rst_n) full  |-> (count == DEPTH))
    else $error("SVA: full but count != DEPTH");

  a_empty_count : assert property (@(posedge clk) disable iff (!rst_n) empty |-> (count == 0))
    else $error("SVA: empty but count != 0");

  a_count_range : assert property (@(posedge clk) disable iff (!rst_n) (count <= DEPTH))
    else $error("SVA: count out of range");

  a_write_only  : assert property (@(posedge clk) disable iff (!rst_n)
                    (wr_en && !rd_en && !full) |=> (count == $past(count) + 1))
    else $error("SVA: count did not increment on write");

  a_read_only   : assert property (@(posedge clk) disable iff (!rst_n)
                    (rd_en && !wr_en && !empty) |=> (count == $past(count) - 1))
    else $error("SVA: count did not decrement on read");

  a_write_full  : assert property (@(posedge clk) disable iff (!rst_n)
                    (wr_en && !rd_en && full) |=> (count == $past(count)))
    else $error("SVA: write while full changed count");

  a_read_empty  : assert property (@(posedge clk) disable iff (!rst_n)
                    (rd_en && !wr_en && empty) |=> (count == $past(count)))
    else $error("SVA: read while empty changed count");

  a_rw_same     : assert property (@(posedge clk) disable iff (!rst_n)
                    (wr_en && rd_en && !full && !empty) |=> (count == $past(count)))
    else $error("SVA: simultaneous read/write changed count");


  a_reset_clears : assert property (@(posedge clk) !rst_n |=> (empty && !full && count == 0))
    else $error("SVA: reset did not empty the FIFO");

  a_no_x : assert property (@(posedge clk) disable iff (!rst_n) !$isunknown({full, empty, count}))
    else $error("SVA: X/Z on status flags");

  // the oldest word must not change unless it is read (no corruption, no overwrite when full)
  a_head_stable : assert property (@(posedge clk) disable iff (!rst_n)
                    (!empty && !rd_en) |=> $stable(rd_data))
    else $error("SVA: head word changed without a read");

  a_empty_data_zero : assert property (@(posedge clk) disable iff (!rst_n) empty |-> (rd_data == '0))
    else $error("SVA: rd_data non-zero while empty");

  c_wr_when_full   : cover property (@(posedge clk) disable iff (!rst_n) full && wr_en);
  c_rd_when_empty  : cover property (@(posedge clk) disable iff (!rst_n) empty && rd_en);
  c_rw_when_full   : cover property (@(posedge clk) disable iff (!rst_n) full && wr_en && rd_en);
  c_rw_when_empty  : cover property (@(posedge clk) disable iff (!rst_n) empty && wr_en && rd_en);
  c_rw_mid         : cover property (@(posedge clk) disable iff (!rst_n) wr_en && rd_en && !full && !empty);
  c_almost_full_wr : cover property (@(posedge clk) disable iff (!rst_n) (count == DEPTH-1) && wr_en && !rd_en);
  c_almost_empty_rd: cover property (@(posedge clk) disable iff (!rst_n) (count == 1) && rd_en && !wr_en);

  c_full  : cover property (@(posedge clk) disable iff (!rst_n) full);
  c_empty : cover property (@(posedge clk) disable iff (!rst_n) empty);

endmodule

// Attach the checker to every sync_fifo instance without touching the RTL
bind sync_fifo fifo_sva #(.DATA_WIDTH(DATA_WIDTH), .DEPTH(DEPTH)) u_fifo_sva (.*);
