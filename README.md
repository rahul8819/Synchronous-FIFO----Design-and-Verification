# Synchronous FIFO - SystemVerilog Design & Verification

A single-clock FIFO in SystemVerilog (parameterized data width and depth, default 8 bits × 16 words), verified in Xilinx
Vivado with a self-checking testbench and queue reference model, SystemVerilog assertions (SVA) and functional coverage.
A UVM environment is planned (see Roadmap).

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
| Clock cycles checked against queue model | 12,216 |
| Testbench errors | 0 |
| FIFO filled to capacity | yes (`max_fill = 16`) |
| SVA assertions | 15, 0 failures |
| Functional coverage | 100 % |

Details, waveform and coverage report: [`docs/results.md`](docs/results.md).

## Repository layout

```
rtl/
  sync_fifo_rtl.sv   the FIFO (DUT)
tb/
  sync_fifo_tb.sv    self-checking testbench: directed + random, queue reference model
  sync_fifo_sva.sv   assertion checker + scenario counters, bound into the DUT (simulation only)
  sync_fifo_cov.sv   functional coverage (covergroup), bound into the DUT (simulation only)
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

## Roadmap

- [ ] UVM environment (sequences, driver, monitor, scoreboard, agent, env, fill/drain and random tests) in `uvm/`
