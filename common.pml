#ifndef COMMON_PML
#define COMMON_PML

/* ================================================================
 * COMMON DECLARATIONS
 * One source of truth for constants, shared variables and channels.
 * This model is configured for 3 robots and 2 static picking tasks.
 * ================================================================ */

#ifndef NUM_ROBOTS
#define NUM_ROBOTS 3
#endif

#ifndef NUM_TASKS
#define NUM_TASKS 2
#endif

#define GRID_W 8
#define GRID_H 4
#define NUM_CELLS 32

#define TASK_01 0
#define TASK_02 1

#define NO_ROBOT 255
#define NO_TASK  255
#define NO_CELL  255

#define STALL_THRESHOLD 3
#define MAX_WAIT 9

#define CELL_STATION 15
#define CELL_AISLE_WEST 9
#define CELL_AISLE_EAST 12

/* Numeric direction codes keep robot_dir compact and easy to compare. */
#define AISLE_FREE 0
#define AISLE_FORWARD 1
#define AISLE_BACKWARD 2

#define HOME_CELL(rid) ((rid) * GRID_W)
#define PICK_CELL(tid) ((5 * ((tid) == TASK_01)) + (29 * ((tid) == TASK_02)))

/* One mtype declaration shared by the whole model. */
mtype = {
    /* Robot states */
    IDLE,
    MOVE_TO_SHELF,
    PICKING,
    MOVE_TO_STATION,
    DELIVERING,
    RETURNING_TO_START,

    /* Task states */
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

    /* Synchronous movement phases */
    PHASE_REPORT,
    PHASE_NEGOTIATE,
    PHASE_FALLBACK,
    PHASE_COMMIT,
    PHASE_MONITOR
};

/* ---------- Robot state ---------- */
mtype robot_state[NUM_ROBOTS];
byte  robot_pos[NUM_ROBOTS];
byte  pending_next[NUM_ROBOTS];  /* broadcast movement intention; NO_CELL = stationary */
byte  robot_next[NUM_ROBOTS];    /* locally approved next position; current position = wait */
byte  wait_count[NUM_ROBOTS];
byte  rem_dist[NUM_ROBOTS];
byte  robot_dir[NUM_ROBOTS];   /* 0=free, 1=west-to-east, 2=east-to-west */

/* ---------- Task state (Task Manager is the only writer) ---------- */
mtype task_status[NUM_TASKS];
byte  task_owner[NUM_TASKS];
byte  assignment_count[NUM_TASKS];
byte  completed_count[NUM_TASKS];

/* ---------- Task communication ---------- */
chan tm_request = [NUM_ROBOTS] of {mtype, byte, byte};
mtype tm_reply[NUM_ROBOTS];      /* one response mailbox per robot */

/* ---------- Shared BFS scratch queue ---------- */
byte bfs_queue[NUM_CELLS];

/* ---------- Turn / Traffic Coordinator state ---------- */
/* At most one Robot may occupy the shared transit network. The protected
 * network contains every intermediate walkable cell; only the three home
 * cells and two picking cells are outside it. */
byte transit_owner = NO_ROBOT;

bool system_ready = false;   /* LTL checks start only after init has completed */
mtype turn_phase = PHASE_REPORT;
byte turn_ready_count = 0;
byte last_pos[NUM_ROBOTS];       /* TC snapshot from the previous committed turn */
bool stall_triggered[NUM_ROBOTS];

/* A05: longer waiting wins; shorter remaining distance breaks ties; then lower ID. */
#define HAS_HIGHER_PRIORITY(r1, r2) ( \
    (wait_count[r1] > wait_count[r2]) || \
    ((wait_count[r1] == wait_count[r2]) && (rem_dist[r1] < rem_dist[r2])) || \
    ((wait_count[r1] == wait_count[r2]) && (rem_dist[r1] == rem_dist[r2]) && ((r1) < (r2))) \
)

#define IS_TRAVELLING(i) ( \
    (robot_state[i] == MOVE_TO_SHELF) || \
    (robot_state[i] == MOVE_TO_STATION) || \
    (robot_state[i] == RETURNING_TO_START) \
)

#define IS_ACTIVE_MOVING(i) (IS_TRAVELLING(i) && (pending_next[i] != NO_CELL))

#define HAS_ANY_STALL ( \
    (IS_ACTIVE_MOVING(0) && (wait_count[0] >= STALL_THRESHOLD)) || \
    (IS_ACTIVE_MOVING(1) && (wait_count[1] >= STALL_THRESHOLD)) || \
    (IS_ACTIVE_MOVING(2) && (wait_count[2] >= STALL_THRESHOLD)) \
)

/* This model reserves the connected transit network, not only cells 13-15.
 * Start cells (0, 8, 16) and picking cells (5, 29) are safe terminal cells.
 * All other cell IDs are treated as transit cells; obstacles are never occupied. */
#define IN_TRANSIT_ZONE(c) ( \
    ((c) < NUM_CELLS) && \
    ((c) != 0) && ((c) != 8) && ((c) != 16) && \
    ((c) != 5) && ((c) != 29) \
)

#define HAS_TRANSIT_ENTRY_REQUEST ( \
    (transit_owner == NO_ROBOT) && ( \
        (IS_ACTIVE_MOVING(0) && !IN_TRANSIT_ZONE(robot_pos[0]) && IN_TRANSIT_ZONE(pending_next[0])) || \
        (IS_ACTIVE_MOVING(1) && !IN_TRANSIT_ZONE(robot_pos[1]) && IN_TRANSIT_ZONE(pending_next[1])) || \
        (IS_ACTIVE_MOVING(2) && !IN_TRANSIT_ZONE(robot_pos[2]) && IN_TRANSIT_ZONE(pending_next[2])) \
    ) \
)

/* All robots call this after finishing their work in the current phase.
 * The last robot advances the phase; the others wait until it changes. */
inline sync_phase(curr_phase, next_phase) {
    atomic {
        (turn_phase == curr_phase);
        turn_ready_count++;
        if
        :: (turn_ready_count == NUM_ROBOTS) ->
            turn_ready_count = 0;
            turn_phase = next_phase
        :: else -> skip
        fi
    };
    (turn_phase != curr_phase)
}

/* After normal P2P negotiation, the last Robot sends control to TC when
 * either a stalled mover needs arbitration or a free transit token has a
 * waiting entry request. */
inline sync_negotiate() {
    atomic {
        (turn_phase == PHASE_NEGOTIATE);
        turn_ready_count++;
        if
        :: (turn_ready_count == NUM_ROBOTS) ->
            turn_ready_count = 0;
            if
            :: (HAS_ANY_STALL || HAS_TRANSIT_ENTRY_REQUEST) -> turn_phase = PHASE_FALLBACK
            :: else -> turn_phase = PHASE_COMMIT
            fi
        :: else -> skip
        fi
    };
    (turn_phase != PHASE_NEGOTIATE)
}

/* A global turn is complete only after every Robot has committed. The last
 * Robot enters MONITOR; TC then compares positions with last_pos[] and
 * finally opens the next REPORT phase. The phase barrier is the turn boundary. */
inline sync_commit() {
    atomic {
        (turn_phase == PHASE_COMMIT);
        turn_ready_count++;
        if
        :: (turn_ready_count == NUM_ROBOTS) ->
            turn_ready_count = 0;
            turn_phase = PHASE_MONITOR
        :: else -> skip
        fi
    };
    (turn_phase != PHASE_COMMIT)
}

#endif
