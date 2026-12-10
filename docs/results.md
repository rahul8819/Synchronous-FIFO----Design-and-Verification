# Synchronous FIFO Verification Results

**Tool:** Xilinx Vivado 2024.1, xsim (behavioral simulation)
**Top modules:** `sync_fifo_tb` (plain self-checking testbench) and `sync_fifo_uvm_top` (UVM); `sync_fifo_sva.sv` and `sync_fifo_cov.sv` are bound into the DUT in both
**Test plan:** [`test_plan.md`](test_plan.md)

## 1. Summary

| Item | Result |
|------|--------|
| Clock cycles checked | 12,216 (every output compared against a queue reference model each cycle) |
| Testbench errors | **0** - `TEST PASSED` |
| FIFO reached full | yes (`max_fill = 16`) |
| Blocked operations exercised | 2,404 writes while full, 2,551 reads while empty |
| Assertions | 15, **0 failures** |
| Functional coverage | **100.00 %** (5 coverpoints and 3 crosses fully covered) |
| Simulated time | 122,220 ns |

## 2. Testbench output

Full console capture: [`logs/sync_fifo_console.log`](logs/sync_fifo_console.log)

```
[FIFO_TB] checks=12216 errors=0 max_fill=16 wr_blocked=2404 rd_blocked=2551
[FIFO_TB] ==> TEST PASSED
[FIFO_COV] functional coverage = 100.00 %
[FIFO_SVA] assertions with failures: none
[FIFO_SVA] total assertion failures = 0
```

The blocked counts change from run to run because the random traffic is not seeded.

## 3. Assertion results

`tb/sync_fifo_sva.sv` is bound into the DUT. Assertions checked (all with 0 failures):

`a_not_full_and_empty`, `a_full_count`, `a_empty_count`, `a_count_range`, `a_write_only`, `a_read_only`,
`a_write_full`, `a_read_empty`, `a_rw_same`, `a_rw_full`, `a_rw_empty`, `a_reset_clears`, `a_no_x`,
`a_head_stable`, `a_empty_data_zero`.

## 4. Functional coverage

Generated in Vivado with:

```tcl
write_xsim_coverage
export_xsim_coverage -output_dir cov_report -open_html true
```

![FIFO functional coverage report](images/sync_fifo_functional_coverage_report.jpg)

| Coverpoint / cross | Bins covered |
|--------------------|-------------:|
| `cp_wr`, `cp_rd`, `cp_full`, `cp_empty` | 2 / 2 each |
| `cp_level` (empty, low, mid, high, full) | 5 / 5 |
| `x_wr_full` (write attempted while full / not full) | 4 / 4 |
| `x_rd_empty` (read attempted while empty / not empty) | 4 / 4 |
| `x_rw_level` (every write/read combination at every fill level) | 20 / 20 |
| **Total** | **13 / 13 variable bins, 28 / 28 cross bins = 100 %** |

## 5. Waveform - fill and drain

![FIFO waveform](images/sync_fifo_waveform_fill_drain.jpg)

What the waveform shows (`errors` stays 0 throughout):

- `rst_n` is released at about 40 ns. Before that the status signals are unknown (`X`), which is expected before the first reset edge.
- From about 50 ns `wr_en` is high and `count` rises by one per write; `rd_data` shows the oldest word (`01`).
- `full` goes high when `count` reaches `0x10` (16). Three more writes are attempted and ignored: `wr_blocked` goes from 0 to 3 and `count` stays at 16.
- From about 250 ns `rd_en` is high and the FIFO drains; `rd_data` changes word by word (first-word-fall-through).
- `empty` goes high when `count` returns to 0. Reads attempted while empty are ignored and counted in `rd_blocked`.
- `max_fill` reads `0x10`, confirming the FIFO was filled to capacity.

## 6. Test case status

| Test cases | Method | Status |
|-----------|--------|--------|
| FIFO-TC-01 to 10 (reset, fill, overflow, drain, underflow, simultaneous read/write, wrap-around, mid-run reset) | directed section of `sync_fifo_tb` | PASS |
| FIFO-TC-11 to 13 (random: write-heavy, read-heavy, balanced) | `sync_fifo_tb` | PASS |
| FIFO-TC-20 `fifo_fill_drain_test` as a standalone test | UVM environment | not run (its sequence is also the first part of `fifo_rand_test`) |
| FIFO-TC-21 `fifo_rand_test` (fill/drain + 3 × 1,000 random items) | UVM environment | PASS (section 7) |
| FIFO-TC-30 DEPTH not a power of two | manual | not run |

## 7. UVM results - `fifo_rand_test`

Top: `sync_fifo_uvm_top`, UVM 1.2 (bundled with Vivado xsim). Console capture: [`logs/sync_fifo_uvm_rand_console.log`](logs/sync_fifo_uvm_rand_console.log)

| Item | Result |
|------|--------|
| Cycles checked by the scoreboard (queue model) | 3,051 |
| Writes accepted / reads accepted | 890 / 885 (5 words left in the FIFO at the end of the test) |
| Writes blocked while full / reads blocked while empty | 592 / 662 |
| Scoreboard errors | **0** |
| UVM report summary | `UVM_ERROR : 0`, `UVM_FATAL : 0` |
| Assertions (`sync_fifo_sva.sv`) | 15, **0 failures** |
| Functional coverage (`sync_fifo_cov.sv`) | **100.00 %** |
| Simulated time | 30,545 ns |

```
UVM_INFO sync_fifo_uvm_pkg.sv(211) @ 30545000: uvm_test_top.env.scb [SCB] cycles=3051 writes=890 reads=885 blocked_writes=592 blocked_reads=662 errors=0
UVM_INFO sync_fifo_uvm_pkg.sv(213) @ 30545000: uvm_test_top.env.scb [SCB] *** FIFO TEST PASSED ***
[FIFO_COV] functional coverage = 100.00 %
[FIFO_SVA] total assertion failures = 0
```

The scoreboard checks `empty`, `full`, `count` and `rd_data` against a queue model on every clock cycle outside reset, and
the test applies write-heavy (80 % / 20 %), read-heavy (20 % / 80 %) and balanced traffic after a fill/drain sequence, so
both the full and the empty corner cases are hit many times.

**Coverage report note:** the HTML coverage report in section 4 is from the plain testbench run. For the UVM run, Vivado's
`xcrg` report generator terminated with an internal exception while restoring the database, so only the coverage
percentage printed by `sync_fifo_cov.sv` is available for the UVM run. The covergroup is the same in both runs.
