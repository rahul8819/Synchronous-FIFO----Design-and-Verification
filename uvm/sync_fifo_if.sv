`timescale 1ns/1ps
// -----------------------------------------------------------------------------
// fifo_if.sv : interface for sync_fifo (fixed to DATA_WIDTH=8, DEPTH=16)
// -----------------------------------------------------------------------------
interface sync_fifo_if (input logic clk, input logic rst_n);
  logic       wr_en, rd_en;
  logic [7:0] wr_data;
  logic [7:0] rd_data;
  logic       full, empty;
  logic [4:0] count;

  initial begin
    wr_en = 1'b0; rd_en = 1'b0; wr_data = '0;
  end

  clocking drv_cb @(posedge clk);
    default input #1step output #1;
    output wr_en, rd_en, wr_data;
  endclocking

  clocking mon_cb @(posedge clk);
    default input #1step;
    input rst_n, wr_en, rd_en, wr_data, rd_data, full, empty, count;
  endclocking
endinterface
