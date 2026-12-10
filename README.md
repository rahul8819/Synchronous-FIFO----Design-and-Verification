# Synchronous FIFO - SystemVerilog Design & Verification

A single-clock FIFO in SystemVerilog (parameterized data width and depth, default 8 bits × 16 words), verified in Xilinx
Vivado with a self-checking testbench and queue reference model, a UVM environment, SystemVerilog assertions (SVA) and
functional coverage.

## Design

- Parameters: `DATA_WIDTH` (default 8), `DEPTH` (default 16, must be a power of two - checked at elaboration).
- Outputs: `full`, `empty`, `count`, and `rd_data`.
- First-word-fall-through read: `rd_data` shows the oldest word while the FIFO is not empty (0 when empty); `rd_en` pops it.
- A write while full and a read while empty are ignored (no overwrite, no underflow).
- Simultaneous read and write: both happen when possible; at full only the read happens, at empty only the write happens.
- Synchronous active-low reset. Pointers have one extra bit to tell full from empty.

## Verification summary (Vivado 2024.1, xsim)

| Item | Result |
|------|--------|
| Plain testbench: clock cycles checked against queue model | 12,216, 0 errors, FIFO filled to capacity (`max_fill = 16`) |
| UVM `fifo_rand_test`: cycles checked by scoreboard | 3,051 (890 writes, 885 reads, 592 blocked writes, 662 blocked reads), 0 errors |
| SVA assertions | 15, 0 failures (plain and UVM runs) |
| Functional coverage | 100 % (plain and UVM runs) |

Details, waveform, coverage report and UVM results: [`docs/results.md`](docs/results.md).

## Repository layout

```
rtl/
  sync_fifo_rtl.sv   the FIFO (DUT)
tb/
  sync_fifo_tb.sv    self-checking testbench: directed + random, queue reference model
  sync_fifo_sva.sv   assertion checker + scenario counters, bound into the DUT (simulation only)
  sync_fifo_cov.sv   functional coverage (covergroup), bound into the DUT (simulation only)
uvm/
  sync_fifo_if.sv        interface with clocking blocks
  sync_fifo_uvm_pkg.sv   transaction, sequences, driver, monitor, scoreboard (queue model), agent, env, tests
  sync_fifo_uvm_top.sv   UVM top (clock, reset, interface, DUT, run_test)
docs/
  test_plan.md       verification plan: features, test cases, assertions, coverage, exit criteria
  results.md         simulation results, assertion summary, coverage report, waveform
  logs/              console output of the runs
  images/            waveform and coverage report screenshots
```

## How to run (Vivado)

1. Create an RTL project. Add `rtl/sync_fifo_rtl.sv` as a **design source**.
2. Add `tb/sync_fifo_tb.sv`, `tb/sync_fifo_sva.sv` and `tb/sync_fifo_cov.sv` as **simulation sources** (the last two are simulation only).
3. Set the simulation top to `sync_fifo_tb` and the runtime to run until the end:
   ```tcl
   set_property top sync_fifo_tb [get_filesets sim_1]
   set_property -name {xsim.simulate.runtime} -value {-all} -objects [get_filesets sim_1]
   ```
4. Run Behavioral Simulation. Expect `errors=0`, `TEST PASSED`, the assertion summary and `functional coverage = 100.00 %`.
5. Coverage report (with the simulation still open):
   ```tcl
   write_xsim_coverage
   export_xsim_coverage -output_dir cov_report -open_html true
   ```

### UVM run

1. Add `uvm/sync_fifo_if.sv`, `uvm/sync_fifo_uvm_pkg.sv` and `uvm/sync_fifo_uvm_top.sv` as **simulation sources** (keep `sync_fifo_sva.sv` and `sync_fifo_cov.sv`).
2. Enable the UVM library and select the UVM top:
   ```tcl
   set_property top sync_fifo_uvm_top [get_filesets sim_1]
   set_property -name {xsim.compile.xvlog.more_options} -value {-L uvm} -objects [get_filesets sim_1]
   set_property -name {xsim.elaborate.xelab.more_options} -value {-L uvm} -objects [get_filesets sim_1]
   set_property -name {xsim.simulate.runtime} -value {-all} -objects [get_filesets sim_1]
   ```
3. Run Behavioral Simulation. The default test is `fifo_rand_test` (fill/drain, then write-heavy, read-heavy and balanced random traffic).
   To run the fill/drain-only test:
   ```tcl
   set_property -name {xsim.simulate.xsim.more_options} -value {-testplusarg UVM_TESTNAME=fifo_fill_drain_test} -objects [get_filesets sim_1]
   ```

## Roadmap

- [x] Self-checking testbench, SVA and functional coverage
- [x] UVM environment with queue-model scoreboard and fill/drain + random sequences (`fifo_rand_test` passing)
- [ ] Standalone run of `fifo_fill_drain_test`
