`timescale 1ns/1ps
// -----------------------------------------------------------------------------
// sync_fifo_rtl.sv : single-clock FIFO, first-word-fall-through read
//   * DEPTH must be a power of two
//   * wr_en while full   -> ignored (no overwrite)
//   * rd_en while empty  -> ignored
//   * rd_data shows the oldest word whenever !empty (0 when empty); rd_en pops it
//   * synchronous active-low reset
// -----------------------------------------------------------------------------
module sync_fifo_rtl #(
  parameter int DATA_WIDTH = 8,
  parameter int DEPTH      = 16
)(
  input  logic                    clk,
  input  logic                    rst_n,
  input  logic                    wr_en,
  input  logic                    rd_en,
  input  logic [DATA_WIDTH-1:0]   wr_data,
  output logic [DATA_WIDTH-1:0]   rd_data,
  output logic                    full,
  output logic                    empty,
  output logic [$clog2(DEPTH):0]  count
);

  localparam int ADDR_W = $clog2(DEPTH);

  initial begin
    if ((DEPTH & (DEPTH - 1)) != 0)
      $fatal(1, "sync_fifo: DEPTH (%0d) must be a power of two", DEPTH);
  end

  logic [DATA_WIDTH-1:0] mem [DEPTH];
  logic [ADDR_W:0]       wr_ptr, rd_ptr;   // extra MSB distinguishes full from empty

  assign empty = (wr_ptr == rd_ptr);
  assign full  = (wr_ptr[ADDR_W] != rd_ptr[ADDR_W]) &&
                 (wr_ptr[ADDR_W-1:0] == rd_ptr[ADDR_W-1:0]);
  assign count = wr_ptr - rd_ptr;

  wire do_wr = rst_n && wr_en && !full;
  wire do_rd = rst_n && rd_en && !empty;

  always_ff @(posedge clk) begin
    if (!rst_n) begin
      wr_ptr <= '0;
      rd_ptr <= '0;
    end else begin
      if (do_wr) wr_ptr <= wr_ptr + 1'b1;
      if (do_rd) rd_ptr <= rd_ptr + 1'b1;
    end
  end

  always_ff @(posedge clk) begin
    if (do_wr) mem[wr_ptr[ADDR_W-1:0]] <= wr_data;
  end

  assign rd_data = empty ? '0 : mem[rd_ptr[ADDR_W-1:0]];

endmodule
