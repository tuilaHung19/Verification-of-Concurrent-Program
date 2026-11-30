# Warehouse Robot Coordination – merged PROMELA model

*This readme.md is no longer correct, given that updates have been made*

This folder combines the supplied modules from `MODEL.rar`:

- Hung: Task Manager, task request protocol, P05/P07 task lifecycle properties, Task Manager test
- Vinh: 6x3 Environment, map movement helpers, P02 task uniqueness + P03 environment properties, Environment and uniqueness tests
- Dung: A05 movement-priority macros, Traffic Coordinator, P04/P06 properties, coordination test

## Important scope note

The supplied archive does **not** contain An's real `robot.pml`. Therefore:

- `main.pml` is a runnable **integration demonstration** of Environment + Task Manager + Traffic Coordinator.
- `IntegrationDemoDriver` is a temporary test driver that performs the actions normally performed by Robot processes.
- Robot 1 is used as a traffic-only participant in the fallback scenario; its full task lifecycle is not simulated in this demo.
- It is not a replacement for An's final Robot component. Once `robot.pml` is available, the team should remove/replace `IntegrationDemoDriver` and start `Robot(i)` processes from `main.pml`.

The supplied Dung `protocol.pml` contains A05 and active-movement macros, not a movement channel. The current Traffic Coordinator uses shared movement snapshots (`robot_pos`, `robot_next`, `pending_next`, `wait_count`, `rem_dist`) and `turn_phase`. No P2P channel implementation was present in the archive, so none has been invented here.

## Unified module layout

```text
warehouse_merged/
├── common.pml
├── task_protocol.pml
├── movement_protocol.pml
├── environment.pml
├── task_manager.pml
├── traffic_coordinator.pml
├── main.pml
├── properties/
│   ├── task_properties.pml
│   ├── task_uniqueness_properties.pml
│   ├── environment_properties.pml
│   └── coordination_properties.pml
└── tests/
    ├── task_manager_test.pml
    ├── task_uniqueness_test.pml
    ├── environment_test.pml
    └── coordination_test.pml
```

`common.pml` is now the **only** shared declaration file. Do not include both of the original `common.pml` files from the archive; they declared overlapping but incompatible variables, constants, channels and `mtype` values.

## Integration decisions made

1. Vinh's 6x3 map (18 cells) is retained. Dung's older `NUM_CELLS 12` declaration was not used.
2. One unified `mtype` declaration contains robot states, task states, task events/replies, aisle directions and turn phases.
3. Hung's task interface is retained: `tm_request` carries `{event, robot_id, task_id}` and `tm_reply[rid]` is the response mailbox.
4. The older `claim_req`, `claim_res` and `delivery_done` channels from Dung's common file were removed from the combined model because they did not match Hung's event-based Task Manager interface and were not used by the supplied Traffic Coordinator.
5. Vinh's cell types remain numeric (`C_FLOOR`, `C_AISLE`, etc.). Dung's TC was adjusted to use `C_AISLE` through `AISLE_OK`, rather than the incompatible `NARROW_AISLE` mtype value.
6. `env_move()` now updates `cell_owner[]` and `robot_pos[]` in the same atomic operation. This avoids an intermediate state where the two representations of robot position disagree.
7. `assignment_count[]` and `completed_count[]` are verification counters for P02/P07, not additional lifecycle states. P02 is kept in Vinh’s `task_uniqueness_properties.pml`; P05/P07 remain in Hưng’s `task_properties.pml`.
8. `robot_task[]` was not retained. The Task Manager checks whether a robot already owns an active task by scanning `task_owner[]` and active task statuses.

## Run the combined demo

Run these commands from this folder (the folder containing `main.pml`):

```powershell
spin -p -g -l -s -r main.pml
```

Create and compile the verifier:

```powershell
spin -a main.pml
gcc -O2 -o pan.exe pan.c
```

Run selected properties, for example:

```powershell
.\pan.exe -a -N p02_task01_unique
.\pan.exe -a -N p05_task01
.\pan.exe -a -N p07_task01_terminal
.\pan.exe -a -N p03_cell
.\pan.exe -a -N p06_starvation_free_r0
```

P04 is currently asserted by the coordination test at `PHASE_COMMIT`; it is not an inline LTL formula in the supplied Dung property file.

To run the Task Manager test independently, change to `tests` first because its includes are relative to that folder:

```powershell
cd tests
spin -p -g -l -s -r task_manager_test.pml
spin -a task_manager_test.pml
gcc -O2 -o pan.exe pan.c
.\pan.exe
.\pan.exe -a -N p05_task01
.\pan.exe -a -N p07_task01_terminal
```

Other standalone component tests can be run from the `tests` folder in the same way:

```powershell
spin -p -g -l -s -r environment_test.pml
spin -p -g -l -s -r coordination_test.pml
spin -p -g -l -s -r task_uniqueness_test.pml
```

For the P02 test, create a fresh verifier and select Vinh's property:

```powershell
spin -a task_uniqueness_test.pml
gcc -O2 -o pan.exe pan.c
.\pan.exe -a -N p02_task01_unique
.\pan.exe -a -N p02_task02_unique
```

Each test is a separate entry-point model with its own `init`. Do **not** include these test files in `main.pml`; doing so would introduce multiple `init` processes and mock clients into the integrated model.

## Change the number of robots

The default is 3. The shared configuration is in `common.pml`:

```promela
#ifndef NUM_ROBOTS
#define NUM_ROBOTS 3
#endif
```

For a five-robot model, from the folder containing `main.pml`:

```powershell
spin -DNUM_ROBOTS=5 -a main.pml
gcc -O2 -o pan.exe pan.c
```

For a ten-robot model:

```powershell
spin -DNUM_ROBOTS=10 -a main.pml
gcc -O2 -o pan.exe pan.c
```

The task model and current task properties are explicitly written for two tasks (`TASK_01`, `TASK_02`). Increasing `NUM_TASKS` requires expanding task selection, task-to-shelf mapping, assertions and properties. Vinh's P03 and Dung's P04/P06 formulas also explicitly enumerate three robots, so those properties need generalization before claiming that the 5- or 10-robot configuration is fully covered.

## Ownership when An's Robot component arrives

- Environment initializes the map and exposes `cell_type[]`, `cell_owner[]`, `ADJ`, `MOVE_ALLOWED`, `env_move`, and task-to-shelf cell mapping.
- Task Manager owns writes to `task_status[]`, `task_owner[]`, `assignment_count[]`, `completed_count[]`, and `tm_reply[]`.
- Robot owns updates to `robot_state[]`, sends `tm_request`, reads task data, and submits movement intents.
- Traffic Coordinator reads movement snapshots and writes arbitration decisions to `robot_next[]` / `stall_triggered[]`; the Robot/turn driver commits an approved move using `env_move()`.

Keep one writer per shared variable. Agree on the exact Robot process signature, movement turn protocol and message/state ownership before replacing the demo driver.

## Validation note

This bundle was assembled by inspecting and reconciling the files from the supplied archive. The current execution environment does not have the SPIN executable, so the combined model has **not** been compiled or verified here. Run the commands above on the team's SPIN 6.5.1 installation and address any parser/version-specific diagnostics before treating it as a verified model.
