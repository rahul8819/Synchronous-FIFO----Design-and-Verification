`timescale 1ns/1ps
`include "uvm_macros.svh"
// -----------------------------------------------------------------------------
// fifo_uvm_top.sv : UVM top-level (clock, reset, interface, DUT, run_test)
//   Default test = fifo_rand_test. Override with: -testplusarg UVM_TESTNAME=fifo_fill_drain_test
// -----------------------------------------------------------------------------
module sync_fifo_uvm_top;
  import uvm_pkg::*;
  import sync_fifo_uvm_pkg::*;

  logic clk   = 1'b0;
  logic rst_n = 1'b0;
  always #5 clk = ~clk;

  initial begin                       // hold reset for 4 clocks, release just after an edge
    repeat (4) @(posedge clk);
    #1 rst_n = 1'b1;
  end

  sync_fifo_if fif (clk, rst_n);

  sync_fifo_rtl #(.DATA_WIDTH(8), .DEPTH(16)) dut (
    .clk     (clk),
    .rst_n   (rst_n),
    .wr_en   (fif.wr_en),
    .rd_en   (fif.rd_en),
    .wr_data (fif.wr_data),
    .rd_data (fif.rd_data),
    .full    (fif.full),
    .empty   (fif.empty),
    .count   (fif.count)
  );

  initial begin
    uvm_config_db #(virtual sync_fifo_if)::set(null, "*", "vif", fif);
    run_test("fifo_rand_test");
  end
endmodule
