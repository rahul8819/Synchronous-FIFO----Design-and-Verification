`timescale 1ns/1ps
// -----------------------------------------------------------------------------
// sync_fifo_cov.sv : functional coverage for sync_fifo, bound into every instance
//               (SIMULATION ONLY). Used by BOTH the plain testbench and the UVM
//               environment - add it as a simulation source in either run.
//
// Sampled on every clock edge outside reset, using the values seen just before
// the edge. Level bins assume DEPTH = 16.
// -----------------------------------------------------------------------------
module sync_fifo_cov #(
  parameter int DATA_WIDTH = 8,
  parameter int DEPTH      = 16
)(
  input logic                    clk,
  input logic                    rst_n,
  input logic                    wr_en,
  input logic                    rd_en,
  input logic                    full,
  input logic                    empty,
  input logic [$clog2(DEPTH):0]  count
);

  covergroup fifo_cg with function sample(bit wr, bit rd, bit f, bit e, int cnt);
    option.per_instance = 1;

    cp_wr    : coverpoint wr;
    cp_rd    : coverpoint rd;
    cp_full  : coverpoint f;
    cp_empty : coverpoint e;
    cp_level : coverpoint cnt { bins empty_lvl = {0}; bins low = {[1:4]}; bins mid = {[5:11]};
                                bins high = {[12:15]}; bins full_lvl = {DEPTH}; }

    x_wr_full  : cross cp_wr, cp_full;            // write attempted while full / not full
    x_rd_empty : cross cp_rd, cp_empty;           // read attempted while empty / not empty
    x_rw_level : cross cp_wr, cp_rd, cp_level;    // every write/read combination at every fill level
  endgroup

  fifo_cg cg = new();

  always @(posedge clk) begin
    if (rst_n === 1'b1 && !$isunknown({wr_en, rd_en, full, empty, count}))
      cg.sample(wr_en, rd_en, full, empty, int'(count));
  end

  final $display("[FIFO_COV] functional coverage = %0.2f %%", cg.get_inst_coverage());
endmodule

// Attach the coverage collector to every sync_fifo instance without touching the RTL
bind sync_fifo_rtl sync_fifo_cov #(.DATA_WIDTH(DATA_WIDTH), .DEPTH(DEPTH)) u_sync_fifo_cov (.*);
