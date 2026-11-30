# Combined model contract (current 3-component integration)

## Entry points

- `main.pml`: integrated demonstration entry point. It starts TaskManager and TrafficCoordinator and uses `IntegrationDemoDriver` as a temporary robot-side test driver.
- `tests/task_manager_test.pml`: standalone Task Manager test, with mock TestRobot clients.
- `tests/task_uniqueness_test.pml`: Vinh's P02 test using the real TaskManager (not a stub).
- `tests/environment_test.pml`: standalone Environment test.
- `tests/coordination_test.pml`: standalone Traffic Coordinator test using Vinh's map.

Each entry point includes `common.pml` exactly once and owns its own `init`. Never include a test file in `main.pml`.

## Single-writer ownership

| Data | Writer | Readers |
|---|---|---|
| `robot_state[]` | Robot / test driver | Task Manager, Traffic Coordinator, properties |
| `robot_pos[]` | Robot through `env_move()` | Environment properties, Traffic Coordinator |
| `cell_type[]`, map constants | Environment initialization | Robot, Traffic Coordinator |
| `cell_owner[]`, `aisle_dir`, `aisle_count`, `robot_dir[]` | `env_move()` / Environment | Robot, Traffic Coordinator, properties |
| `task_status[]`, `task_owner[]` | TaskManager | Robot, properties |
| `assignment_count[]`, `completed_count[]` | TaskManager | Properties / tests |
| `tm_reply[]` | Robot initializes to `REPLY_NONE`; TaskManager writes final reply | Corresponding Robot |
| `robot_next[]`, `stall_triggered[]`, `turn_phase` | Robot/turn driver prepares intents and phase; TrafficCoordinator writes arbitration result and commit phase | Robot/turn driver, properties |
| `pending_next[]`, `wait_count[]`, `rem_dist[]` | Robot/turn driver | TrafficCoordinator, properties |

## Task protocol

`tm_request` has three fields:

1. `event`: `EV_CLAIM`, `EV_START`, or `EV_COMPLETE`
2. `rid`: Robot ID
3. `tid`: Task ID

The corresponding robot waits on `tm_reply[rid]` for `REPLY_OK` or `REPLY_REJECTED`. There is one outstanding Task Manager request per robot. The Task Manager is the only writer of task lifecycle/ownership data.

## Movement protocol in the supplied Dung code

The supplied `protocol.pml` does not declare a P2P/movement channel. It defines:

- `HAS_HIGHER_PRIORITY(r1,r2)` for A05
- `IS_ACTIVE_MOVING(i)`

The Traffic Coordinator reads shared intent snapshots and wakes at `PHASE_FALLBACK`. It writes `robot_next[]` and `turn_phase = PHASE_COMMIT`. The Robot/turn controller must then commit an approved move through `env_move()`.

The full REPORT -> NEGOTIATE -> FALLBACK -> COMMIT barrier and normal P2P movement negotiation must be supplied/connected by An and Dung when their final Robot implementation is available. The current demo driver prepares those phases for illustration but does not implement the full distributed negotiation protocol.

## Environment contract

- Map is 6x3, with 18 cells.
- Start cells: 0, 6, 12.
- Narrow aisle cells: 8, 9.
- Pick cells: 4 and 16.
- Picking Station: 5.
- Obstacles: 2, 3, 14, 15.
- Task-to-pick-cell mapping in the demo: `task_shelf_cell[0] = 4`, `task_shelf_cell[1] = 16`.

`env_move(r, from, to)` performs a single atomic map move: it checks adjacency, walkability, occupancy and aisle direction, updates `cell_owner[]`, updates `robot_pos[]`, and updates aisle occupancy/direction state.

## Pending integration from An

The archive contains no `robot.pml`. When An provides it, agree and connect:

- actual `proctype Robot(byte rid)` signature
- task selection and `selected_task` local variable
- exact moment of `EV_START` and `EV_COMPLETE`
- Robot's use of `task_shelf_cell[]` and Environment map helpers
- movement intent snapshot updates and turn-phase synchronization
- normal P2P conflict resolution and TC fallback call

Then replace `IntegrationDemoDriver` in `main.pml` with the real Robot process creation loop.
