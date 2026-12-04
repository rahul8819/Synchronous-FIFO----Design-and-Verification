# FIFO Error Injection

Purpose: prove that the testbench, scoreboard and assertions really **detect** bugs, not just pass on a correct design.
`rtl/sync_fifo.sv` contains 8 deliberate bugs, each switched on at run time by a plusarg. With no plusarg (or `BUG=0`)
the design is correct. The hooks exist only in simulation: Vivado defines `SYNTHESIS`, so synthesis sees the clean design.

## How to run in Vivado

Set the plusarg in the Tcl console, then relaunch the simulation (Run Behavioral Simulation):

```tcl
# plain testbench (top = fifo_tb)
set_property -name {xsim.simulate.xsim.more_options} -value {-testplusarg BUG=3} -objects [get_filesets sim_1]

# UVM (top = fifo_uvm_top): keep the test name as well
set_property -name {xsim.simulate.xsim.more_options} -value {-testplusarg UVM_TESTNAME=fifo_rand_test -testplusarg BUG=3} -objects [get_filesets sim_1]

# back to the correct design
set_property -name {xsim.simulate.xsim.more_options} -value {} -objects [get_filesets sim_1]
```

Expected output for a bug run (plain testbench):

```
[FIFO_TB] *** ERROR INJECTION ACTIVE: BUG=3 - failures are EXPECTED ***
ERROR: [..] full=... expected=...
ERROR: FIFO_SVA a_full_count failed: full but count != DEPTH | full=1 ...
[FIFO_TB] ==> BUG 3 DETECTED (testbench caught the injected bug)
[FIFO_SVA] total assertion failures = <many>
```

UVM prints `*** BUG 3 DETECTED (scoreboard caught the injected bug) ***`. If a bug is **not** caught the message says
`ESCAPED` - that would be a hole in the verification. Only the first 10-20 errors are printed.

## Bug catalogue

| BUG | Injected fault | Spec rule violated | Caught by (plain TB) |
|-----|----------------|--------------------|----------------------|
| 1 | write accepted while full (overflow) | F7 | queue model, SVA `a_count_range` |
| 2 | read accepted while empty (underflow) | F8 | queue model, SVA `a_count_range` |
| 3 | `full` asserts one word early (at 15) | F5 | queue model, SVA `a_full_count` |
| 4 | `rd_data` forced to 0 when one word is left | F3, F4 | queue model, SVA `a_head_stable` |
| 5 | last memory location stores bit 0 inverted | F4 (data integrity) | **queue model only** - no assertion checks data values |
| 6 | `count` drops the wrap bit | F11 | queue model, SVA `a_count_range` |
| 7 | write accepted at full when a read happens in the same cycle | F9 | queue model, SVA `a_rw_full` |
| 8 | reset does not clear the read pointer | F1 | queue model, SVA `a_count_range` |

Plain testbench: all 8 bugs were detected (checked in simulation outside Vivado), and the correct design passes.
BUG 5 shows why a scoreboard / reference model is needed in addition to assertions.

## Expected behaviour in the UVM tests

| Test | Bugs it should detect |
|------|-----------------------|
| `fifo_rand_test` | all 8 |
| `fifo_fill_drain_test` | 1-6 and 8. **BUG 7 escapes**: fill/drain never reads and writes in the same cycle; the random test catches it. |

BUG 8 shows up in the UVM run as unknown (X) status flags after reset, because the read pointer is never initialised.
