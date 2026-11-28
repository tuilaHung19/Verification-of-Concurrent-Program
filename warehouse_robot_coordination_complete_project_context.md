# WAREHOUSE ROBOT COORDINATION SYSTEM – COMPLETE PROJECT CONTEXT & SPECIFICATION

> **Document Purpose:** This document consolidates all architectural decisions, requirements revisions, formal verification properties, team assignments, workflow rules, `model_contract.md`, and PROMELA code skeletons established for the **2D Warehouse Robot Coordination System** project. It is structured as a complete, self-contained knowledge base for AI coding agents (Antigravity) and team members.

---

## PART 1: SYSTEM ARCHITECTURE & CORE DESIGN DECISIONS

The project models a **2D Warehouse Robot Coordination System** built on a **Hybrid Coordination Architecture** (distributed-first P2P execution with centralized task management and centralized-assisted fallback traffic coordination), formally modeled in **PROMELA** and verified using **SPIN**.

### 1.1 Four Architectural Pillars
1. **Warehouse Environment (2D Fixed Grid):**
   * **Static Shelves (`SHELF`) & Obstacles (`OBSTACLE`):** Blocked cells; items are picked from designated adjacent walkable cells.
   * **Normal Aisles (`WALKABLE`):** Standard two-way walkable cells allowing multi-directional movement and intersections.
   * **Narrow Aisle (`NARROW_AISLE`):** A bidirectional, single-file corridor (1 cell wide). Robots traveling in the same direction may follow one another in single file, governed by **direction-based access control** (only one travel direction admitted at a time; opposing-direction robots must `WAIT` outside the entrance until the corridor clears).
   * **Robot Start (`START`):** Dedicated parking area accommodating all modeled idle robots.
   * **Picking Station (`STATION`):** Single drop-off cell with strict capacity of `1` robot at a time.
   * **Exclusions:** **No Waiting Bay** and **No Pull-out Bay** exist in the layout.
2. **Task Manager (`TaskManager` – Centralized):**
   * Publishes incoming orders as `AVAILABLE` tasks.
   * Idle robots parked at `START` compete by sending `CLAIM_REQUEST` messages.
   * Processes claims **atomically and nondeterministically** (first valid request processed wins in SPIN, enabling exhaustive exploration of all claim orderings) so each task is assigned to at most one robot, and each robot holds at most one task.
   * Marks delivered tasks as `COMPLETED` permanently (irreversible).
3. **Autonomous Robots (`Robot(id)` – Decentralized):**
   * Computes static shortest paths independently for three sequential trip legs:
     1. `START` $\to$ `Pick Cell`
     2. `Pick Cell` $\to$ `STATION`
     3. `STATION` $\to$ `START`
   * **No dynamic re-planning** and **no backtracking**. When blocked, the robot remains at its current cell (`WAIT`), keeps its active movement state, sets `robot_next[i] = robot_pos[i]`, and preserves its intended next cell in `pending_next[i]`.
   * Broadcasts movement status/intent every synchronous turn and negotiates routine cell conflicts peer-to-peer (P2P) using **Priority Rule A05**:
     1. Higher `wait_count` (longer waiting time) wins.
     2. Tie-breaker 1: Shorter remaining path distance (`rem_dist`) wins.
     3. Tie-breaker 2: Lower `robot_id` wins.
   * Enters `IDLE` **only after** physically returning to `START` (`RETURNING_TO_START` $\to$ `IDLE`).
4. **Traffic Coordinator (`TrafficCoordinator` – Centralized-Assisted):**
   * Does **not** plan paths, reserve standard grid cells, or approve routine moves.
   * Passively monitors global movement reports and tracks consecutive stationary turns **strictly for active robots with a valid `pending_next` request** (`MOVE_TO_SHELF`, `MOVE_TO_STATION`, `RETURNING_TO_START`). Robots in `IDLE`, `PICKING`, and `DELIVERING` are excluded.
   * Triggers **Prolonged Stall Arbitration** when an active robot remains stationary for $K$ consecutive turns (`STALL_THRESHOLD`), enforcing safe move/wait decisions under Priority Rule A05 without re-routing and without violating any safety invariants.

### 1.2 Alignment Decisions Between Requirements PDF & PROMELA Model
* **Initial Task State:** Unified as `AVAILABLE` (replacing `CREATED` from earlier drafts) across `model_contract.md` and PROMELA files.
* **Claim Arbitration Rule:** Modeled as atomic nondeterministic first-accepted assignment in PROMELA so SPIN verifies all possible interleavings of simultaneous claims (rather than restricting claims solely by static distance).
* **State `WAIT` Representation:** `WAIT` is **not** a separate `mtype` state; a waiting robot remains in its active movement state (`MOVE_TO_SHELF`, `MOVE_TO_STATION`, or `RETURNING_TO_START`) with `robot_next[i] == robot_pos[i]` and `pending_next[i] != NO_CELL`.

---

## PART 2: REQUIREMENTS DOCUMENT SPECIFICATION (REVISED SECTIONS 1–6)

This section contains the complete, instructor-aligned specification for the Requirements Report (fixing all 5 major conflicts identified during review: `IDLE` state timing, narrow-aisle head-on prevention, prolonged stall vs. full deadlock scope, circular liveness assumption in A09, and diagram synchronization).

### Section 1 – System Purpose and Scope
This project models an automated warehouse in which autonomous mobile robots (AMRs) pick items from storage shelves and deliver them to a single Picking Station. The baseline model starts with three robots and is designed to scale up to ten robots sharing the same warehouse grid. The primary objective is to complete customer orders efficiently and safely while preventing collisions and resource conflicts.

The scope covers order handling, task allocation, and multi-robot movement coordination. The system is formally modeled in PROMELA and verified with SPIN to check safety and progress properties. Each robot calculates a static shortest path independently for each trip leg. Dynamic path re-planning and backtracking are excluded from the system design; when the next planned cell is blocked, a robot waits at its current cell until movement becomes possible.

### Section 2 – System Components

#### 2.1 Warehouse Environment
The warehouse is represented as a fixed 2D grid map composed of the following zones:
* **Static Shelves (Obstacles):** Blocked grid cells storing inventory; items are picked from designated adjacent walkable cells.
* **Normal Aisles:** Standard two-way walkable grid cells allowing multi-directional movement and intersections.
* **Narrow Aisle:** A bidirectional, single-file corridor (one cell wide). Robots traveling in the same direction may follow one another in single file, whereas opposing-direction traffic is coordinated via directional access control so opposing robots cannot enter simultaneously and cause head-on encounters.
* **ROBOT START:** A dedicated parking zone accommodating all modeled idle robots.
* **Picking Station:** A single drop-off location with a strict capacity of one robot at a time.

No Waiting Bay or Pull-out Bay is included in the warehouse layout. Figure 1 illustrates the top-down 2D physical layout of the warehouse.

#### 2.2 Task Manager
The Task Manager is the central component responsible for receiving warehouse orders, generating picking tasks, and tracking task states to ensure every task is processed and completed exactly once. Each task follows a strict four-state lifecycle:

`AVAILABLE -> ASSIGNED -> IN_PROGRESS -> COMPLETED`

Task allocation and lifecycle progression operate as follows:
1. When an order arrives, the Task Manager creates a picking task in the `AVAILABLE` state and publishes it as unassigned.
2. Idle robots parked at `ROBOT START` compete to claim available tasks by sending claim requests.
3. The Task Manager arbitrates simultaneous claims atomically—confirming a single winner (`ASSIGNED`)—while losing robots remain `IDLE` at `ROBOT START` and may attempt to claim other available tasks.
4. Each robot holds at most one task at a time, and each task is assigned to at most one robot.
5. Once the assigned robot begins navigating toward the shelf, the task transitions to `IN_PROGRESS`. When the item is delivered at the Picking Station, the Task Manager updates the task to `COMPLETED`. Completed tasks are permanently closed and cannot be claimed or processed again.

#### 2.3 Autonomous Robot (Warehouse Pick-and-Deliver)
Each of the $N$ identical AMRs executes pick-and-deliver jobs within a distributed-first, centralized-assisted architecture. Rather than relying on a central path planner, each robot computes static shortest paths locally for each leg of its trip and negotiates routine cell conflicts with peers.

A robot progresses through the following lifecycle states:

`IDLE (at ROBOT START) -> MOVE_TO_SHELF -> PICKING -> MOVE_TO_STATION -> DELIVERING -> RETURNING_TO_START -> IDLE`

**Core Responsibilities:**
* **Job Claiming:** While `IDLE` at `ROBOT START` (holding no active task or pending movement request), request an unassigned task from the Task Manager.
* **Static Trip Planning:** Compute static shortest paths through walkable cells for three sequential trip legs: (1) `ROBOT START` to the target shelf pick cell, (2) the pick cell to the `Picking Station`, and (3) the `Picking Station` back to `ROBOT START`.
* **Local Movement & P2P Negotiation:** Advance at most one grid cell per turn along the planned static path. At every turn, broadcast a movement report and negotiate local cell conflicts peer-to-peer (P2P) over the common broadcast bus using a shared priority policy (longer waiting time has higher priority; shorter remaining distance and Robot ID break ties).
* **Stationary Waiting (No Re-planning or Backtracking):** If access to the next cell or narrow-aisle entry is denied, remain at the current cell (`WAIT`), retain the pending movement request, and resume along the original static route once cleared.
* **Yielding to Traffic Coordinator Arbitration:** Comply with safe move/wait arbitration issued by the Traffic Coordinator if forced to remain stationary with a pending movement request for $K$ consecutive turns.
* **Item Handling & Return to Base:** Pick the item at the shelf (`PICKING`), transport and drop it off at the Picking Station (`DELIVERING`), and then transition to `RETURNING_TO_START`. A robot returns to `IDLE` only after physically reaching `ROBOT START`.

#### 2.4 Traffic Coordinator
The Traffic Coordinator (TC) provides global occupancy visibility and fallback prolonged-stall arbitration under synchronous, turn-based execution. The TC does not compute robot routes, reserve standard grid cells, or approve routine moves.

**Core Duties:**
* **Passive Movement Monitoring:** Observe per-turn movement reports broadcast by all robots—structured as `(Current Cell, Requested Next Cell, Robot State, Turn)`—and track consecutive stationary turns strictly for active robots with pending movement requests (`MOVE_TO_SHELF`, `MOVE_TO_STATION`, and `RETURNING_TO_START`). Robots in `IDLE`, `PICKING`, or `DELIVERING` states have no pending movement request and are excluded from stall monitoring.
* **Prolonged Stall Arbitration:** Whenever an active robot with a pending movement request remains stationary at the same cell for $K$ consecutive turns, the TC intervenes to arbitrate move/wait priority among conflicting robots. TC arbitration enforces safe move/wait decisions without path re-planning and without violating any grid, narrow-aisle, or Picking Station safety constraints.

**Shared Resources and Coordination Rules:**

| Resource | Coordination and Capacity Rule |
| :--- | :--- |
| **Grid Cells** | Strict capacity of one robot per cell. Direct head-on position swapping between adjacent robots is prohibited. Routine conflicts are resolved via P2P negotiation. |
| **Narrow Aisle** | Bidirectional, single-file corridor governed by direction-based access control. Only one travel direction is admitted at a time: robots moving in the admitted direction may enter and follow one another in single file, while opposing-direction robots must wait outside the aisle entrance until all robots inside have exited and the directional lock is released. |
| **Picking Station** | Single-capacity drop-off cell (maximum one robot at a time), protected by single-cell mutual exclusion and P2P/TC move-wait coordination. |
| **Idle Robots** | `IDLE` applies exclusively to robots parked at `ROBOT START` with no active task and no pending movement request (`Requested Next Cell = None`). |

### Section 3 – Functional Requirements

| ID | Requirement |
| :--- | :--- |
| **FR01** | The system shall receive warehouse orders and create picking tasks in the `AVAILABLE` state. |
| **FR02** | Available idle robots shall compete to claim unassigned tasks, and the Task Manager shall arbitrate simultaneous requests so each task is assigned (`ASSIGNED`) to at most one robot. |
| **FR03** | The system shall update task status to `COMPLETED` upon delivery, ensuring a completed task cannot be claimed or processed again. |
| **FR04** | Job acquisition: A robot shall claim at most one task at a time and only while in the `IDLE` state at `ROBOT START`. |
| **FR05** | Navigation to the picking location: The robot shall compute a static shortest path for each trip leg and, if the next cell is blocked, wait at its current cell without dynamic re-planning or backtracking. |
| **FR06** | Transport to the drop-off point: Upon picking an item at the target shelf, the robot shall transport and deliver it to the Picking Station along its static path. |
| **FR07** | Robots shall exchange movement intentions, negotiate ordinary movement conflicts peer-to-peer using a shared priority policy, and obey narrow-aisle directional coordination rules. |
| **FR08** | The Traffic Coordinator shall monitor active robot positions with pending movement requests and initiate safe move/wait arbitration when a robot remains stationary for $K$ consecutive turns. The intervention shall not violate movement safety constraints. |
| **FR09** | The system shall enforce single-robot occupancy at the Picking Station (capacity of one) through single-cell mutual exclusion and safe conflict handling. |

### Section 4 – How the System Works
The Task Manager, Autonomous Robots, Traffic Coordinator, and Picking Station coordinate through four operational phases:
1. **Task publishing and claiming:** The Task Manager publishes tasks. Idle robots wait at Robot Start and compete to claim available tasks. The Task Manager arbitrates simultaneous requests and confirms one winner (`ASSIGNED`).
2. **Movement coordination:** Each robot calculates a path to the shelf and then to the Picking Station. Robots share their next movements and negotiate conflicts. The narrow aisle is bidirectional but single-file. Robots may follow each other but cannot pass side by side. Only one travel direction may use the narrow aisle at a time; opposing-direction robots must wait outside until the aisle is clear. If the next cell is blocked, the robot waits at its current position and continues along the same path when movement is allowed. They do not re-plan or backtrack their routes.
3. **Traffic coordination:** The Traffic Coordinator monitors active robots with pending movement requests (excluding `IDLE`, `PICKING`, and `DELIVERING` robots). Whenever an active robot remains stationary for $K$ consecutive turns, the TC initiates safe move/wait arbitration without re-routing.
4. **Picking, delivery, and return:** The robot picks up the item and delivers it to the Picking Station, where the Task Manager marks the task as `COMPLETED`. The robot then transitions to `RETURNING_TO_START`, computes a static return path back to `ROBOT START`, and enters `IDLE` only upon arrival.

### Section 5 – Properties to Be Verified

| ID | Property | Description |
| :--- | :--- | :--- |
| **P01** | **Collision Avoidance** | Robots must not occupy the same cell or traverse the same edge in opposite directions in the same movement step. |
| **P02** | **Task Uniqueness** | An active task is assigned to at most one robot at a time. |
| **P03** | **Mutual Exclusion and Aisle Safety** | Shared resources must not exceed their capacity; opposing-direction traffic must not enter the narrow aisle simultaneously. |
| **P04** | **Prolonged Stall Arbitration** | When an active robot with a pending request remains stationary for $K$ turns, TC initiates safe move/wait arbitration without violating safety constraints. |
| **P05** | **Liveness** | Each assigned task eventually completes under the stated assumptions (deadlock-free route topology and fair scheduling) in Section 6. |
| **P06** | **Starvation Freedom** | Each valid pending movement request eventually receives permission under fairness and deadlock-free path assumptions. |
| **P07** | **Exactly-Once Task Completion** | Each assigned task reaches `COMPLETED` exactly once and does not return to an earlier task state. |
| **R01** | **Return-to-Start Liveness** | Every robot completing a delivery eventually returns to `ROBOT START` before transitioning to `IDLE`. |

### Section 6 – System Assumptions

| ID | Assumption |
| :--- | :--- |
| **A01** | The warehouse uses a fixed grid map with static shelves, two-way normal aisles, and a bidirectional single-file narrow aisle. No waiting bay is used. |
| **A02** | Robots use static shortest paths for each leg, do not replan or backtrack, and wait at their current cell when blocked. |
| **A03** | Each grid cell and the Picking Station has capacity one. Narrow-aisle access is coordinated so only one direction is admitted at a time. |
| **A04** | The Task Manager publishes tasks and confirms claims; a robot holds at most one task. |
| **A05** | Movement priority is consistently defined. Waiting time increases while a request remains blocked; shorter remaining distance and lowest Robot ID are used as tie-breakers. |
| **A06** | TC counts stationary turns only for active robots with pending movement requests; `IDLE`, `PICKING`, and `DELIVERING` are excluded. |
| **A07** | A robot becomes `IDLE` only after returning to Robot Start; the parking area can accommodate the modeled robots. |
| **A08** | Communication is reliable, each robot reports once per turn, and robot hardware failures are excluded. |
| **A09** | The model uses a finite task set, valid static paths, finite picking/delivery duration, and fair scheduling assumptions. |

### Diagrams Specification (Figure 1 & Figure 2)
* **Figure 1 (Warehouse Layout):** Top-down 2D physical layout showing only `ROBOT START`, `Normal Aisle`, `Narrow Aisle` (with alternating directional access arrows), `Shelf` obstacles, and `PICKING STATION`. Remove `Waiting Bay`, remove `Traffic Coordinator` box from the physical floor plan, and remove backtracking arrows.
* **Figure 2 (Task Lifecycle Diagram):**

```mermaid
stateDiagram-v2
    [*] --> AVAILABLE : Order arrives (FR01)
    AVAILABLE --> AVAILABLE : No IDLE robot at ROBOT START
    AVAILABLE --> ASSIGNED : Idle AMR claims & TM confirms winner (FR02)
    ASSIGNED --> IN_PROGRESS : AMR computes static path & starts moving (FR05)
    
    state IN_PROGRESS {
        [*] --> MOVE_TO_SHELF
        MOVE_TO_SHELF --> MOVE_TO_SHELF : Blocked / P2P or TC arbitration (WAIT)
        MOVE_TO_SHELF --> PICKING : Reaches shelf pick cell
        PICKING --> MOVE_TO_STATION : Item picked, computes static path
        MOVE_TO_STATION --> MOVE_TO_STATION : Blocked / P2P or TC arbitration (WAIT)
        MOVE_TO_STATION --> DELIVERING : Reaches Picking Station (FR09)
    }

    IN_PROGRESS --> COMPLETED : Item dropped off & TM updates status (FR03)
    COMPLETED --> [*]
    
    note right of COMPLETED
        Post-completion robot cycle:
        1. AMR enters RETURNING_TO_START
        2. Follows static path to ROBOT START
        3. Enters IDLE only upon arrival (A07)
    end note
```

---

## PART 3: TEAM DIVISION, REPOSITORY STRUCTURE & SPIN VERIFICATION WORKFLOW

### 3.1 Finalized Team Responsibilities (Cross-Verification Model)
A core principle of this workflow is **separating component implementation ownership from property verification ownership** where beneficial, while requiring **every member** to write PROMELA code, build a standalone test harness, run SPIN locally, and re-verify all properties on the integrated model.

| Member | Git Branch | Primary PROMELA Files | Standalone Test Files | Assigned Properties | Key Responsibilities |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Vinh** | `feature/environment` | `environment.pml`<br>`properties/environment_properties.pml` | `tests/environment_test.pml`<br>`tests/task_uniqueness_test.pml` | **P02** (Task Uniqueness)<br>**P03** (Mutual Exclusion & Aisle Safety) | Warehouse grid, cell IDs, adjacency matrix, obstacles, `START`, `STATION`, `NARROW_AISLE` directional lock; tests P02 against Hưng's `TaskManager()`. |
| **An** | `feature/robot` | `robot.pml`<br>`properties/robot_properties.pml` | `tests/robot_test.pml` | **P01** (Collision Avoidance)<br>**R01** (Return-to-Start Liveness) | `Robot(id)` state machine, task claiming, static path traversal, `WAIT` with `pending_next` preservation, pick, deliver, return to `START`. |
| **Dũng** | `feature/coordination` | `protocol.pml`<br>`traffic_coordinator.pml`<br>`properties/coordination_properties.pml` | `tests/coordination_test.pml` | **P04** (Prolonged Stall Arbitration)<br>**P06** (Starvation Freedom) | Message channels/interfaces, P2P intent exchange, Priority Rule A05, `TrafficCoordinator()` monitoring & $K$-turn fallback arbitration, narrow-aisle fairness. |
| **Hưng** | `feature/task-manager` | `task_manager.pml`<br>`common.pml` (shared)<br>`main.pml` (integration)<br>`properties/system_properties.pml` | `tests/task_manager_test.pml`<br>`tests/system_test.pml` | **P05** (Task Liveness)<br>**P07** (Exactly-Once Task Completion) | `TaskManager()` atomic assignment & completion lifecycle, maintaining `common.pml`, integrating all modules in `main.pml`, end-to-end & circular-wait/blocked-return scenarios. |

### 3.2 Repository Directory Structure

```text
warehouse-robot-coordination/
│
├── docs/
│   ├── model_contract.md
│   ├── test_plan.md
│   └── verification_results.md
│
├── promela/
│   ├── common.pml
│   ├── environment.pml
│   ├── robot.pml
│   ├── protocol.pml
│   ├── task_manager.pml
│   ├── traffic_coordinator.pml
│   ├── main.pml
│   │
│   ├── properties/
│   │   ├── environment_properties.pml
│   │   ├── robot_properties.pml
│   │   ├── coordination_properties.pml
│   │   └── system_properties.pml
│   │
│   └── tests/
│       ├── environment_test.pml
│       ├── task_uniqueness_test.pml
│       ├── robot_test.pml
│       ├── coordination_test.pml
│       ├── task_manager_test.pml
│       └── system_test.pml
│
├── scenarios/
│   ├── normal.md
│   ├── simultaneous_claims.md
│   ├── narrow_aisle.md
│   ├── circular_wait.md
│   └── blocked_return.md
│
├── web/
│   └── (React simulation interface consuming SPIN execution traces)
│
└── README.md
```

### 3.3 Two-Level Testing & SPIN CLI Execution Standard
* **Level 1 – Module Testing:** Each member tests their `.pml` module independently inside `tests/<module>_test.pml` using mock processes/inputs before merging into `dev`.
* **Level 2 – Integrated Model Checking:** All real processes run concurrently inside `main.pml`, verifying `P01–P07` and `R01` across progressive configurations:
  1. `2 robots, 1 task`: Basic compilation and claim flow.
  2. `3 robots, 2 tasks`: Simultaneous task competition and P2P movement negotiation.
  3. `3 robots, narrow aisle`: Directional access exclusivity and opposing-direction fairness.
  4. `3 robots, circular wait / blocked return`: Stress-testing `P04`, `P05`, `P06`, `R01` and capturing counterexamples to document design boundaries.

**Standard SPIN Verification Commands (run from `promela/`):**
```powershell
# 1. Guided/random simulation to inspect an execution trace
spin -p -g -l tests/environment_test.pml

# 2. Generate C verifier (pan.c)
spin -a tests/environment_test.pml

# 3. Compile verifier
gcc -O2 -o pan.exe pan.c

# 4. Run safety verification (assertions, deadlocks, invalid end states)
.\pan.exe

# 5. Run LTL liveness verification (acceptance cycles; add -f only if weak fairness is explicitly justified)
.\pan.exe -a

# 6. Replay counterexample trail when an error is found
spin -t -p -g -l tests/environment_test.pml
```

**Verification Result Classification Rules:**
* `PASS`: Verified with zero errors across the **complete** state space under stated assumptions.
* `FAIL`: SPIN produced a counterexample trail violating an assertion or LTL formula.
* `NOT VERIFIED`: Not yet executed, or search terminated prematurely due to memory/depth limits (never mark partial searches as `PASS`).

---

## PART 4: FINALIZED `docs/model_contract.md`

### 4.1 System Scope & Baseline Configuration
* **Components:** Warehouse Environment, Autonomous Robots (`N`), Task Manager (`1`), Traffic Coordinator (`1`), Picking Station (`1`, capacity = `1`).
* **Baseline Model Size:** `NUM_ROBOTS = 3`, `NUM_TASKS = 2`, finite static 2D grid map (`NUM_CELLS = 12`), stall threshold `STALL_THRESHOLD = 3` turns.
* **Boundaries:** Static shortest paths per trip leg; no dynamic re-planning, no backtracking, no Waiting Bay / Pull-out Bay.

### 4.2 Robot Variables & Ownership
**Robot States (`mtype`):** `IDLE` $\to$ `MOVE_TO_SHELF` $\to$ `PICKING` $\to$ `MOVE_TO_STATION` $\to$ `DELIVERING` $\to$ `RETURNING_TO_START` $\to$ `IDLE`

| Variable | Type | Owner (Writer) | Readers | Meaning |
| :--- | :--- | :--- | :--- | :--- |
| `robot_state[i]` | `mtype` | `Robot(i)` | All | Current lifecycle state of robot `i`. |
| `robot_pos[i]` | `byte` | `Robot(i)` (Phase 4) | All | Current grid cell ID occupied by robot `i`. |
| `robot_next[i]` | `byte` | `Robot(i)` (Phase 2/3) | All | Approved target cell for current turn (`== robot_pos[i]` if waiting). |
| `pending_next[i]` | `byte` | `Robot(i)` | TC, Peers | Intended next cell along static path (`NO_CELL` when `IDLE`, `PICKING`, `DELIVERING`). |
| `wait_count[i]` | `byte` | `Robot(i)` (Phase 4) | TC, Peers | Consecutive turns blocked with a valid `pending_next[i]`. |
| `rem_dist[i]` | `byte` | `Robot(i)` | Peers, TC | Remaining steps on current trip leg (tie-breaker for A05). |
| `robot_task[i]` | `byte` | `Robot(i)` | TM, All | Assigned task ID (`NO_TASK` when `IDLE`). |
| `stall_triggered[i]` | `bool` | `TrafficCoordinator` | `Robot(i)` | Set `true` in Phase 3 when `wait_count[i] >= K` and `pending_next[i] != NO_CELL`. |

### 4.3 Task Variables & Ownership
**Task States (`mtype`):** `AVAILABLE` $\to$ `ASSIGNED` $\to$ `IN_PROGRESS` $\to$ `COMPLETED`

| Variable | Type | Owner (Writer) | Readers | Meaning |
| :--- | :--- | :--- | :--- | :--- |
| `task_status[t]` | `mtype` | `TaskManager` | All | Current state of task `t`. |
| `task_owner[t]` | `byte` | `TaskManager` | All | Robot ID assigned to task `t` (`NO_ROBOT` if `AVAILABLE`). |
| `task_shelf_cell[t]` | `byte` | `Environment` (Init) | `Robot(i)` | Target pick cell ID adjacent to shelf for task `t`. |
| `completed_count[t]` | `byte` | `TaskManager` | Properties | Number of times task `t` transitioned to `COMPLETED` (must be $\le 1$ for P07). |

### 4.4 Environment & Communication Interfaces
* **Environment Variables:**
  * `cell_type[c]` (`mtype`): `WALKABLE`, `OBSTACLE`, `SHELF`, `START`, `STATION`, `NARROW_AISLE`.
  * `cell_owner[c]` (`byte`): Robot ID currently occupying cell `c` (`NO_ROBOT` if empty).
  * `adj[u * NUM_CELLS + v]` (`bool`): Accessed via macro `ADJ(u, v)`.
  * `aisle_direction` (`mtype`): `DIR_NONE`, `DIR_FORWARD`, or `DIR_BACKWARD`.
  * `aisle_count` (`byte`): Number of robots inside `NARROW_AISLE` cells (resets `aisle_direction = DIR_NONE` when `aisle_count == 0`).
* **Channels (`protocol.pml`):**
  * `chan claim_req = [NUM_ROBOTS] of { byte, byte };` (`robot_id`, `task_id`)
  * `chan claim_rep[NUM_ROBOTS] = [1] of { mtype, byte };` (`CLAIM_ACCEPTED` or `CLAIM_REJECTED`, `task_id`)
  * `chan delivery_done = [NUM_ROBOTS] of { byte, byte };` (`robot_id`, `task_id`)

### 4.5 Synchronous 4-Phase Turn Cycle
1. **`PHASE_REPORT`:** All robots (including `IDLE`, `PICKING`, `DELIVERING`) report position, state, and `pending_next[i]` (`NO_CELL` if stationary by state).
2. **`PHASE_NEGOTIATE`:** Active robots with `pending_next[i] != NO_CELL` check cell occupancy, `NARROW_AISLE` directional lock, and peer intents, resolving conflicts via **Priority Rule A05** (`wait_count` desc $\to$ `rem_dist` asc $\to$ `robot_id` asc).
3. **`PHASE_FALLBACK`:** TC inspects active robots with `pending_next[i] != NO_CELL` (`IDLE`, `PICKING`, `DELIVERING` excluded). If `wait_count[i] >= STALL_THRESHOLD`, TC sets `stall_triggered[i] = true` and arbitrates safe move/wait priority without re-routing or violating P01/P03.
4. **`PHASE_COMMIT`:** Approved robots update `robot_pos[i] = robot_next[i]`, update `cell_owner` and `aisle_count`, and reset `wait_count[i] = 0`; blocked robots stay put and increment `wait_count[i]`.

---

## PART 5: PROMELA SKELETON FILES (`common.pml` & `main.pml`)

### 5.1 `promela/common.pml`
```promela
/* =========================================================================
 * common.pml - Shared Constants, Types, Global State & Channels
 * Maintained by: Hung (Agreed by Vinh, An, Dung, Hung)
 * ========================================================================= */

#define NUM_ROBOTS      3
#define NUM_TASKS       2
#define NUM_CELLS       12
#define MAX_PATH_LEN    8
#define STALL_THRESHOLD 3

#define NO_ROBOT        255
#define NO_TASK         255
#define NO_CELL         255

/* Single unified mtype for maximum compatibility across SPIN versions */
mtype = {
    /* Robot states */
    IDLE, MOVE_TO_SHELF, PICKING, MOVE_TO_STATION, DELIVERING, RETURNING_TO_START,
    /* Task states */
    AVAILABLE, ASSIGNED, IN_PROGRESS, COMPLETED,
    /* Cell types */
    WALKABLE, OBSTACLE, SHELF, START, STATION, NARROW_AISLE,
    /* Narrow aisle directions */
    DIR_NONE, DIR_FORWARD, DIR_BACKWARD,
    /* Turn synchronization phases */
    PHASE_REPORT, PHASE_NEGOTIATE, PHASE_FALLBACK, PHASE_COMMIT,
    /* Claim replies */
    CLAIM_ACCEPTED, CLAIM_REJECTED
};

/* --- Environment State (Owner: Vinh) --- */
mtype cell_type[NUM_CELLS];
byte  cell_owner[NUM_CELLS];
bool  adj[NUM_CELLS * NUM_CELLS];
#define ADJ(u, v) adj[(u) * NUM_CELLS + (v)]

mtype aisle_direction = DIR_NONE;
byte  aisle_count     = 0;

/* --- Robot State & Turn Snapshot (Owner: An) --- */
mtype robot_state[NUM_ROBOTS];
byte  robot_pos[NUM_ROBOTS];
byte  robot_next[NUM_ROBOTS];
byte  pending_next[NUM_ROBOTS];
byte  wait_count[NUM_ROBOTS];
byte  rem_dist[NUM_ROBOTS];
byte  robot_task[NUM_ROBOTS];

/* --- Task State (Owner: Hung) --- */
mtype task_status[NUM_TASKS];
byte  task_owner[NUM_TASKS];
byte  task_shelf_cell[NUM_TASKS];
byte  completed_count[NUM_TASKS]; /* Used for P07 verification */

/* --- Coordination & Turn Sync (Owner: Dung & Hung) --- */
bool  stall_triggered[NUM_ROBOTS];
bool  robot_reported[NUM_ROBOTS];
bool  robot_negotiated[NUM_ROBOTS];
bool  robot_committed[NUM_ROBOTS];
mtype turn_phase = PHASE_REPORT;

/* --- Communication Channels (Interface Owner: Dung) --- */
chan claim_req = [NUM_ROBOTS] of { byte, byte };             /* robot_id, task_id */
chan claim_rep[NUM_ROBOTS] = [1] of { mtype, byte };         /* CLAIM_ACCEPTED/REJECTED, task_id */
chan delivery_done = [NUM_ROBOTS] of { byte, byte };         /* robot_id, task_id */
```

### 5.2 `promela/main.pml`
```promela
/* =========================================================================
 * main.pml - Integrated System Entry Point
 * Maintained by: Hung
 * ========================================================================= */

#include "common.pml"
#include "environment.pml"
#include "protocol.pml"
#include "task_manager.pml"
#include "traffic_coordinator.pml"
#include "robot.pml"

/* Include property files for integrated verification */
#include "properties/environment_properties.pml"
#include "properties/robot_properties.pml"
#include "properties/coordination_properties.pml"
#include "properties/system_properties.pml"

init {
    byte i;
    atomic {
        /* Initialize global arrays */
        for (i : 0 .. NUM_CELLS - 1) {
            cell_owner[i] = NO_ROBOT;
        }
        for (i : 0 .. NUM_TASKS - 1) {
            task_status[i] = AVAILABLE;
            task_owner[i] = NO_ROBOT;
            completed_count[i] = 0;
        }
        for (i : 0 .. NUM_ROBOTS - 1) {
            robot_state[i] = IDLE;
            robot_next[i] = NO_CELL;
            pending_next[i] = NO_CELL;
            wait_count[i] = 0;
            rem_dist[i] = 0;
            robot_task[i] = NO_TASK;
            stall_triggered[i] = false;
        }

        /* Initialize map topology & starting positions (from environment.pml) */
        init_warehouse_map();

        /* Spawn core processes */
        run TaskManager();
        run TrafficCoordinator();
        for (i : 0 .. NUM_ROBOTS - 1) {
            run Robot(i);
        }
    }
}
```