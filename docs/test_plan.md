# Synchronous FIFO Verification Test Plan

| | |
|---|---|
| **DUT** | `rtl/sync_fifo.sv` (`DATA_WIDTH = 8`, `DEPTH = 16`) |
| **Tools** | Xilinx Vivado / xsim, SystemVerilog, UVM 1.2 (bundled with xsim) |
| **Verification methods** | Self-checking testbench with queue model, UVM environment, SVA assertions, functional coverage |

## 1. Scope

**In scope:** reset, write/read data integrity and ordering, `full` / `empty` / `count` flags, overflow and
underflow protection, simultaneous read/write, pointer wrap-around, and reset during operation.

**Out of scope:** multiple clock domains / asynchronous FIFO behaviour, asynchronous reset, `DATA_WIDTH` or
`DEPTH` values other than 8 / 16 in the UVM environment (the interface is fixed), and gate-level simulation.

## 2. Features and specification

| ID | Feature | Specification |
|----|---------|---------------|
| F1 | Reset | synchronous active-low; after reset `empty=1`, `full=0`, `count=0` |
| F2 | Write | `wr_en` while not full stores `wr_data` and increments `count` |
| F3 | Read | FWFT: `rd_data` shows the oldest word while not empty; `rd_en` pops it |
| F4 | Ordering | first in, first out |
| F5 | Full flag | `full` when `count == DEPTH` |
| F6 | Empty flag | `empty` when `count == 0`; `rd_data = 0` while empty |
| F7 | Overflow protection | `wr_en` while full is ignored; stored data is not corrupted |
| F8 | Underflow protection | `rd_en` while empty is ignored |
| F9 | Simultaneous R/W | both happen if possible; at full only the read happens, at empty only the write happens |
| F10 | Pointer wrap-around | correct operation after pointers pass the end of memory |
| F11 | Count | `count` always equals the number of stored words |

## 3. Verification environment

| Component | File | Role |
|-----------|------|------|
| Plain testbench | `tb/fifo_tb.sv` | Directed + random stimulus, queue reference model, cycle-by-cycle output checks |
| Assertions | `tb/fifo_sva.sv` | Properties bound into the DUT (simulation only) |
| Coverage | `tb/fifo_cov.sv` | Covergroup bound into the DUT; used by both the plain and the UVM run |
| UVM environment | `uvm/fifo_uvm_pkg.sv` | One transaction per clock; monitor samples every cycle; scoreboard keeps a queue model |

Plain testbench check each cycle: `empty`, `full`, `count`, and `rd_data` (oldest word, or 0 if empty) against the model.

## 4. Test cases

### 4.1 Plain testbench (`fifo_tb.sv`)

| TC ID | Feature | Scenario | Expected | Checked by |
|-------|---------|----------|----------|-----------|
| FIFO-TC-01 | F1 | Hold reset 3 cycles, release | `empty=1`, `full=0`, `count=0` | TB, SVA `a_reset_clears` |
| FIFO-TC-02 | F2, F5 | Write 16 words (1..16) back to back | `full=1`, `count=16` | TB, SVA `a_full_count` |
| FIFO-TC-03 | F7 | 3 more writes (data EE) while full | ignored: `count` stays 16, stored data unchanged | TB, SVA `a_write_full`, `a_head_stable` |
| FIFO-TC-04 | F3, F4, F6 | Read 16 words | data comes out 1..16 in order; `empty=1`, `count=0` at the end | TB, SVA `a_read_only`, `a_empty_count` |
| FIFO-TC-05 | F8 | 3 more reads while empty | ignored: still empty, `count=0` | TB, SVA `a_read_empty` |
| FIFO-TC-06 | F9 | Read + write together while empty | only the write happens: `count=1` | TB |
| FIFO-TC-07 | F9 | Read + write together at mid level (5 cycles) | `count` unchanged, data order preserved | TB, SVA `a_rw_same` |
| FIFO-TC-08 | F9 | Read + write together while full | only the read happens: `count=15` | TB |
| FIFO-TC-09 | F10 | 5 rounds of (13 writes, then 13 reads) with random data | data correct; pointers wrap past the end | TB |
| FIFO-TC-10 | F1 | Write 7 words, then reset mid-operation | FIFO empty, old data gone | TB, SVA `a_reset_clears` |
| FIFO-TC-11 | F2-F11 | Random traffic, write-heavy (80 % write / 20 % read), 4,000 cycles | all outputs match the model every cycle | TB, SVA, coverage |
| FIFO-TC-12 | F2-F11 | Random traffic, read-heavy (20 % / 80 %), 4,000 cycles | same | TB, SVA, coverage |
| FIFO-TC-13 | F2-F11 | Random traffic, balanced (50 % / 50 %), 4,000 cycles | same | TB, SVA, coverage |

Pass requires `errors=0`, `max_fill = 16`, and both blocked-write and blocked-read events observed.

### 4.2 UVM tests

| TC ID | Test | Sequence | Purpose |
|-------|------|----------|---------|
| FIFO-TC-20 | `fifo_fill_drain_test` | 20 writes, then 20 reads (`fifo_fill_drain_seq`) | Fill to full + overflow attempts, then drain to empty + underflow attempts (F2-F8) |
| FIFO-TC-21 | `fifo_rand_test` | fill/drain, then 3 × 1,000 random items: write-heavy 80/20, read-heavy 20/80, balanced 50/50 | Random traffic at all fill levels, simultaneous R/W, natural pointer wrap-around (F2-F11) |

All UVM tests are checked by the scoreboard (queue model) and the bound SVA checker; coverage comes from the bound `fifo_cov.sv`.
Mid-run reset (FIFO-TC-10) is covered by the plain testbench only.

### 4.3 Manual / optional test case

| TC ID | Scenario | Expected |
|-------|----------|----------|
| FIFO-TC-30 | Instantiate with `DEPTH = 12` (not a power of two) | elaboration-time `$fatal` message from `sync_fifo` |

### 4.4 Error-injection test cases

Run with `-testplusarg BUG=<n>`; details in `docs/error_injection.md`. Pass = the run reports `BUG <n> DETECTED`.

| TC ID | BUG | Injected fault | Expected detector |
|-------|-----|----------------|-------------------|
| FIFO-TC-40 | 1 | write accepted while full | queue model, `a_count_range` |
| FIFO-TC-41 | 2 | read accepted while empty | queue model, `a_count_range` |
| FIFO-TC-42 | 3 | `full` one word early | queue model, `a_full_count` |
| FIFO-TC-43 | 4 | `rd_data` = 0 when one word is left | queue model, `a_head_stable` |
| FIFO-TC-44 | 5 | last memory location stores bit 0 inverted | queue model only (no assertion checks data) |
| FIFO-TC-45 | 6 | `count` drops the wrap bit | queue model, `a_count_range` |
| FIFO-TC-46 | 7 | write accepted at full when read happens too | queue model, `a_rw_full` (needs simultaneous R/W: plain TB and `fifo_rand_test` only) |
| FIFO-TC-47 | 8 | reset does not clear read pointer | queue model, `a_count_range` |

## 5. Assertions (`tb/fifo_sva.sv`)

| Assertion | Property |
|-----------|----------|
| `a_not_full_and_empty` | `full` and `empty` never both 1 |
| `a_full_count`, `a_empty_count`, `a_count_range` | flags agree with `count`; `count <= DEPTH` |
| `a_write_only`, `a_read_only` | `count` +1 / -1 on a lone write / read |
| `a_write_full`, `a_read_empty` | blocked write / read leaves `count` unchanged |
| `a_rw_same` | simultaneous R/W mid-level leaves `count` unchanged |
| `a_rw_full`, `a_rw_empty` | simultaneous R/W at full: only the read happens; at empty: only the write happens |
| `a_reset_clears` | after reset: empty, not full, `count = 0` |
| `a_no_x` | status flags never X/Z outside reset |
| `a_head_stable` | the oldest word changes only when it is read |
| `a_empty_data_zero` | `rd_data = 0` while empty |

Cover properties: `c_full`, `c_empty`, `c_wr_when_full`, `c_rd_when_empty`, `c_rw_when_full`,
`c_rw_when_empty`, `c_rw_mid`, `c_almost_full_wr`, `c_almost_empty_rd`.

## 6. Functional coverage plan

| Coverpoint / cross | Goal |
|--------------------|------|
| `cp_wr`, `cp_rd`, `cp_full`, `cp_empty` | each seen 0 and 1 |
| `cp_level` | bins: empty (0), low (1-4), mid (5-11), high (12-15), full (16) |
| `x_wr_full` | write attempted while full and while not full |
| `x_rd_empty` | read attempted while empty and while not empty |
| `x_rw_level` | every write/read combination at every fill level |

**Coverage goal:** 100 % functional coverage (`tb/fifo_cov.sv`, separate from the testbench, prints `[FIFO_COV] functional coverage = xx %` at the end) and all `cover property` statements hit. `fifo_fill_drain_test` alone is expected to be below 100 % (no simultaneous read/write).

## 7. Entry / exit criteria

- **Entry:** RTL, testbench and assertions compile with no errors in Vivado.
- **Exit (all must hold):**
  1. `fifo_tb` reports `errors=0` / `TEST PASSED`.
  2. `fifo_fill_drain_test` and `fifo_rand_test` report `*** FIFO TEST PASSED ***` with zero `UVM_ERROR`.
  3. No assertion failures.
  4. Coverage goals met (`[FIFO_COV]` line).
  5. Every injected bug (section 4.4) is detected - none reports `ESCAPED`.
  6. Synthesis shows the memory mapped to distributed RAM and no latches.

## 8. How to run

See `README.md`. Plain: top = `fifo_tb` (sources `fifo_tb.sv`, `fifo_sva.sv`). UVM: top = `fifo_uvm_top`, tests
`fifo_fill_drain_test` / `fifo_rand_test` (select with `-testplusarg UVM_TESTNAME=<test>`).

## 9. Results (fill in after running in Vivado)

| Run | Cycles / items | Errors | Assertion failures | Coverage | Status |
|-----|----------------|--------|--------------------|----------|--------|
| `fifo_tb` | | | | | |
| `fifo_tb` + BUG 1..8 (each) | | | | n/a | DETECTED / ESCAPED |
| `fifo_fill_drain_test` | | | | | |
| `fifo_rand_test` | | | | | |
