#ifndef COMMON_PML
#define COMMON_PML

/*
 * common.pml
 * One shared declaration file for the combined warehouse model.
 * Include this file exactly once in each entry-point model.
 */

// robot number
#ifndef NUM_ROBOTS
#define NUM_ROBOTS 3
#endif
// task type number
#ifndef NUM_TASKS
#define NUM_TASKS 2
#endif
// grid size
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

// task id
#define TASK_01 0
#define TASK_02 1

// undefined/inf type
#define NO_ROBOT 255
#define NO_TASK  255
#define NO_CELL  255

// max path length size
#define MAX_PATH_LEN 32
// limit until Traffic Coordinator's interference 
#define STALL_THRESHOLD 3

/* One unified mtype declaration for all components. */
mtype = {
    /* Robot lifecycle */
    IDLE, // at robot start
    MOVE_TO_SHELF, // going to pick cell
    PICKING, // at pick cell
    MOVE_TO_STATION, // going to picking station
    DELIVERING, // at picking station
    RETURNING_TO_START, // going back to robot start

    /* Task lifecycle */
    AVAILABLE, // can be claimed
    ASSIGNED, // claimed by robot
    IN_PROGRESS, // being done by robot
    COMPLETED, // done by robot

    /* Task Manager events */
    EV_CLAIM, // robot signal - to claim task - task goes from available to assigned
    EV_START, // robot signal - to start task - task goes from assigned to in progress
    EV_COMPLETE, // robot signal - to say task is done - task goes from in progress to completed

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
// state array
mtype robot_state[NUM_ROBOTS];
// position array
byte robot_pos[NUM_ROBOTS];
// next position array
byte robot_next[NUM_ROBOTS];
// pending position (unable to move) array
byte pending_next[NUM_ROBOTS];
// wait count array
byte wait_count[NUM_ROBOTS];
// remaining distance array
byte rem_dist[NUM_ROBOTS];

/* ---------- Task state (written by Task Manager) ---------- */
// task status array
mtype task_status[NUM_TASKS];
// task owner array
byte task_owner[NUM_TASKS];
// pick cell location array
byte task_shelf_cell[NUM_TASKS];
// array for counting task assignment
byte assignment_count[NUM_TASKS];
// array for counting completed task
byte completed_count[NUM_TASKS];

/* One response mailbox per robot. */
// array of reply from robots
mtype tm_reply[NUM_ROBOTS];

/* ---------- Environment state (initialized by Environment) ---------- */
// grid distribution  (type)
byte cell_type[NUM_CELLS];
// 
byte cell_owner[NUM_CELLS];
// direction of the aisle
mtype aisle_dir = AISLE_FREE;
// the number of robot inside an aisle
byte aisle_count = 0;
// aisle direction array
mtype robot_dir[NUM_ROBOTS];

/* ---------- Traffic Coordinator state ---------- */
// array for counting stall triggers
bool stall_triggered[NUM_ROBOTS];
// phases
mtype turn_phase = PHASE_REPORT;

#endif
