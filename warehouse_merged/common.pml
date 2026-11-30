#ifndef COMMON_PML
#define COMMON_PML

/*
 * common.pml
 * One shared declaration file for the combined warehouse model.
 * Include this file exactly once in each entry-point model.
 */

#ifndef NUM_ROBOTS
#define NUM_ROBOTS 3
#endif
#ifndef NUM_TASKS
#define NUM_TASKS 2
#endif
#ifndef NUM_CELLS
#define NUM_CELLS 32
#endif

/* Compatibility aliases for Hung's earlier files. */
#ifndef N_ROBOTS
#define N_ROBOTS NUM_ROBOTS
#endif
#ifndef N_TASKS
#define N_TASKS NUM_TASKS
#endif

#define TASK_01 0
#define TASK_02 1

#define NO_ROBOT 255
#define NO_TASK  255
#define NO_CELL  255

#define MAX_PATH_LEN 32
#define STALL_THRESHOLD 3

/* One unified mtype declaration for all components. */
mtype = {
    /* Robot lifecycle */
    IDLE,
    MOVE_TO_SHELF,
    PICKING,
    MOVE_TO_STATION,
    DELIVERING,
    RETURNING_TO_START,

    /* Task lifecycle */
    AVAILABLE,
    ASSIGNED,
    IN_PROGRESS,
    COMPLETED,

    /* Task Manager events */
    EV_CLAIM,
    EV_START,
    EV_COMPLETE,

    /* Task Manager replies */
    REPLY_NONE,
    REPLY_OK,
    REPLY_REJECTED,

    /* Narrow aisle directions */
    AISLE_FREE,
    AISLE_FORWARD,
    AISLE_BACKWARD,

    /* Traffic coordination phases */
    PHASE_REPORT,
    PHASE_NEGOTIATE,
    PHASE_FALLBACK,
    PHASE_COMMIT
};

/* ---------- Robot state (written by Robot / test driver) ---------- */
mtype robot_state[NUM_ROBOTS];
byte robot_pos[NUM_ROBOTS];
byte robot_next[NUM_ROBOTS];
byte pending_next[NUM_ROBOTS];
byte wait_count[NUM_ROBOTS];
byte rem_dist[NUM_ROBOTS];

/* ---------- Task state (written by Task Manager) ---------- */
mtype task_status[NUM_TASKS];
byte task_owner[NUM_TASKS];
byte task_shelf_cell[NUM_TASKS];
byte assignment_count[NUM_TASKS];
byte completed_count[NUM_TASKS];

/* One response mailbox per robot. */
mtype tm_reply[NUM_ROBOTS];

/* ---------- Environment state (initialized by Environment) ---------- */
byte cell_type[NUM_CELLS];
byte cell_owner[NUM_CELLS];
mtype aisle_dir = AISLE_FREE;
byte aisle_count = 0;
mtype robot_dir[NUM_ROBOTS];

/* ---------- Traffic Coordinator state ---------- */
bool stall_triggered[NUM_ROBOTS];
mtype turn_phase = PHASE_REPORT;

#endif
