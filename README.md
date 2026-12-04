# Synchronous FIFO — Design & Verification (SystemVerilog / UVM)

Single-clock FIFO, parameterized `DATA_WIDTH` (8) and `DEPTH` (16, power of two).
First-word-fall-through read, synchronous active-low reset, `full` / `empty` / `count` outputs.
Writes while full and reads while empty are ignored.

## Layout
```
rtl/  sync_fifo.sv      DUT
tb/   fifo_tb.sv        self-checking TB with queue reference model (directed + random)
      fifo_sva.sv       SVA checker bound into the DUT (simulation only)
      fifo_cov.sv       functional coverage (covergroup) bound into the DUT (simulation only)
uvm/  fifo_if.sv        interface (clocking blocks)
      fifo_uvm_pkg.sv   item, sequences, driver, monitor, scoreboard, agent, env, tests
      fifo_uvm_top.sv   UVM top
docs/ test_plan.md      verification plan: features, test cases, assertions, coverage, exit criteria
      error_injection.md  8 deliberate bugs (+BUG=n) and how each is detected
```

## Run (Vivado xsim)
1. Design source: `rtl/sync_fifo.sv`
2. Simulation sources: `tb/fifo_tb.sv`, `tb/fifo_sva.sv`, `tb/fifo_cov.sv`; top = `fifo_tb`.
3. UVM: add `uvm/*.sv` + `tb/fifo_sva.sv` + `tb/fifo_cov.sv`, top = `fifo_uvm_top`, `-L uvm` for xvlog and xelab.
   Tests: `fifo_fill_drain_test`, `fifo_rand_test`.

## Error injection
Run with `-testplusarg BUG=<1..8>` to switch on a deliberate bug; the testbench must report `BUG <n> DETECTED`.
See `docs/error_injection.md`.
