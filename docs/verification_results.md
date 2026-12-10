# Verification Results

## Toolchain

- SPIN 6.5.1 (31 July 2020)
- GCC 14.2.0 (MSYS2 UCRT64)

## Standalone coordination model

The coordinator no longer wraps its fallback arbitration loop in `atomic`. Assertions were checked with a verifier compiled using `gcc -DNOCLAIM -O2 -o pan_noclaim.exe pan.c`; P06 was checked with weak fairness (`pan -a -f`).

| Property | Result | States stored | Transitions | Depth | Errors |
|---|---:|---:|---:|---:|---:|
| P04 assertions | PASS | 392 | 392 | 393 | 0 |
| P06 robot 0 | PASS | 674 | 2,666 | 785 | 0 |
| P06 robot 1 | PASS | 458 | 890 | 785 | 0 |
| P06 robot 2 | PASS | 392 | 393 | 785 | 0 |

## Integrated coordination test

The merged test is `An/Verification-of-Concurrent-Program-an_robot/warehouse_merged/tests/coordination_test.pml`. P04 assertions were checked without a never claim; P06 used weak fairness.

| Property | Result | States stored | Transitions | Depth | Errors |
|---|---:|---:|---:|---:|---:|
| P04 assertions | PASS | 179 | 179 | 1,377 | 0 |
| P06 robot 0 | PASS | 348 | 1,017 | 1,556 | 0 |
| P06 robot 1 | PASS | 270 | 630 | 1,556 | 0 |
| P06 robot 2 | PASS | 179 | 180 | 1,556 | 0 |

The original P06 formula required `robot_pos[r] == pending_next[r]` in a later state. In the integrated Robot model, a successful move updates the position and clears `pending_next` in one atomic commit, so the verifier could not observe the equality afterward. The formulas now treat `pending_next[r] == NO_CELL` as the protocol's completion acknowledgment. This relies on the Robot code clearing the request only after a successful move or after observing that the robot is already at the requested cell.

## Other integrated component tests

| Properties | Test | Result | States stored | Transitions | Depth | Errors |
|---|---|---:|---:|---:|---:|---:|
| P02 task 01 / task 02 uniqueness | `task_uniqueness_test.pml` | PASS | 28,668 | 52,124 | 144 | 0 |
| P05 task 01 | `task_manager_test.pml` | PASS | 1,563,064 | 5,221,562 | 405 | 0 |
| P05 task 02 | `task_manager_test.pml` | PASS | 1,564,397 | 5,222,955 | 405 | 0 |
| P07 task 01 / task 02 count | `task_manager_test.pml` | PASS | 1,160,493 | 2,370,466 | 405 | 0 |
| P07 task 01 terminal | `task_manager_test.pml` | PASS | 1,836,895 | 5,150,060 | 405 | 0 |
| P07 task 02 terminal | `task_manager_test.pml` | PASS | 1,852,668 | 5,213,023 | 405 | 0 |

## Integrated `main.pml`: incomplete search

`spin -a main.pml` and GCC compilation succeeded. P01, P02 and P03 searches reached SPIN's default maximum depth of 9,999 with `error: max search depth too small`; raising P01's limit to 20,000 still hit the limit after 3,303,475 stored states. The P05 search also hit the default depth limit while exploring millions of states. These runs printed `errors: 0`, but are incomplete and must not be reported as PASS. A full P01-P07 verification of `main.pml` is therefore still outstanding. P04 is assertion-based in the supplied model and is checked by the dedicated coordination test above.

The source tree defines no property named `R01`; clarify its intended formula/name before claiming it was verified. The merged property files contain P01, P02, P03, P04 assertions, P05, P06 and P07.

## Reproduction commands

Run from `promela` for standalone coordination:

```powershell
spin -a tests/coordination_test.pml
gcc -DNOCLAIM -O2 -o pan_noclaim.exe pan.c
.\pan_noclaim.exe -q
gcc -O2 -o pan.exe pan.c
.\pan.exe -a -f -N p06_starvation_free_r0
.\pan.exe -a -f -N p06_starvation_free_r1
.\pan.exe -a -f -N p06_starvation_free_r2
```

For an LTL run to count as complete, confirm it has no `max search depth too small` message in addition to `errors: 0`.
