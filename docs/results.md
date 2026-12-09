# Synchronous FIFO Verification Results

**Tool:** Xilinx Vivado 2024.1, xsim (behavioral simulation)
**Top module:** `sync_fifo_tb` (self-checking testbench, with `sync_fifo_sva.sv` and `sync_fifo_cov.sv` bound into the DUT)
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
| FIFO-TC-20, 21 UVM tests | UVM environment | pending (UVM phase) |
| FIFO-TC-30 DEPTH not a power of two | manual | not run |
