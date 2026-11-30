/* common.pml
 * Shared types and variables for the Warehouse model. Keep these declarations in one place only.
 */

#define N_ROBOTS 3
#define N_TASKS  2

#define TASK_01 0
#define TASK_02 1

#define NO_ROBOT 255

mtype = {
    /* Robot lifecycle states */
    IDLE,
    MOVE_TO_SHELF,
    PICKING,
    MOVE_TO_STATION,
    DELIVERING,
    RETURNING_TO_START,

    /* Task lifecycle states */
    AVAILABLE,
    ASSIGNED,
    IN_PROGRESS,
    COMPLETED,

    /* Events sent from Robot to Task Manager */
    EV_CLAIM,
    EV_START,
    EV_COMPLETE,

    /* Task Manager reply values */
    REPLY_NONE,
    REPLY_OK,
    REPLY_REJECTED
};

/* Written by Robot process; read by Task Manager and other components. */
mtype robot_state[N_ROBOTS];

/* Written by Task Manager; read by Robot process. */
mtype task_status[N_TASKS];
byte task_owner[N_TASKS];

/* One reply slot per robot. Robot sends one request and waits for its reply. 
   Robot resets it to REPLY_NONE before each request.
   Task Manager writes REPLY_OK or REPLY_REJECTED.
*/
mtype tm_reply[N_ROBOTS];