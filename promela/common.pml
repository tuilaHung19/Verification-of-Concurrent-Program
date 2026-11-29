/* ===========================================
* common.pml - Shared Constants, Types, Global States & Channels
* Maintained by: Hung (Agreed by Vinh, An, Dung, Hung)
* ============================================ */

#define NUM_ROBOTS      3
#define NUM_TASKS       2
#define NUM_CELLS       12
#define MAX_PATH_LEN    8
#define STALL_THRESHOLD 3

#define NO_ROBOT        255
#define NO_TASK         255
#define NO_CELL         255

/* Single unified mtype for maximum compaibility across SPIN version */
mtype = {
    // Robot States
    IDLE, MOVE_TO_SHELF, PICKING, MOVE_TO_STATION, DELIVERING, RETURNING_TO_START,
    // Task States
    AVAILABLE, ASSIGNED, IN_PROGRESS, COMPLETED,
    // Cell Types
    WALKABLE, OBSTACLE, SHELF, START, STATION, NARROW_AISLE,
    // Narrow Aisle Direction
    DIR_NONE, DIR_FORWARD, DIR_BACKWARD,
    // Turn Synchronization Phases
    PHASE_REPORT, PHASE_NEGOTIATE, PHASE_FALLBACK, PHASE_COMMIT,
    // Claim Replies
    CLAIM_ACCEPTED, CLAIM_REJECTED
};

/* --- Environment State (Owner: Vinh) --- */
mtype cell_type[NUM_CELLS];
byte cell_owner[NUM_CELLS];
bool adj[NUM_CELLS * NUM_CELLS];
#define ADJ(u, v) adj[(u) * NUM_CELLS + (v)]

mtype aisle_direction = DIR_NONE;
byte aisle_count = 0;

/* --- Robot States & Turn Snapshot (Owner: An) --- */
mtype robot_state[NUM_ROBOTS];
byte robot_pos[NUM_ROBOTS];
byte robot_next[NUM_ROBOTS];
byte pending_next[NUM_ROBOTS];
byte wait_count[NUM_ROBOTS];
byte rem_dist[NUM_ROBOTS];
byte robot_task[NUM_ROBOTS];

/* --- Task State (Owner: Hung) --- */
mtype task_status[NUM_TASKS];
byte task_owner[NUM_TASKS];
byte task_shelf_cell[NUM_TASKS];
byte completed_count[NUM_TASKS]; // Used for P07 verification

/* --- Coordination & Turn Sync. (Owner: Dung & Hung) --- */
bool stall_triggered[NUM_ROBOTS];
bool robot_reported[NUM_ROBOTS];
bool robot_negotiated[NUM_ROBOTS];
bool robot_committed[NUM_ROBOTS];
mtype turn_phase = PHASE_REPORT;

/* --- Communication Channels (Interface Owner: Dung) --- */
chan claim_req = [NUM_ROBOTS] of {byte, byte};          // robot_id, task_id
chan claim_res[NUM_ROBOTS] = [1] of {mtype, byte};      // CLAIM_ACCEPTED/REJECTED, task_id
chan delivery_done = [NUM_ROBOTS] of {byte, byte};     // robot_id. task_id