#include "../common.pml"
#include "../task_protocol.pml"
#include "../task_manager.pml"
#include "../properties/task_properties.pml"

byte done_count = 0;

proctype TestRobot(byte rid) {
    byte selected_task;
    do
    :: robot_state[rid] == IDLE ->
        /* Select one AVAILABLE task. */
        if
        :: task_status[TASK_01] == AVAILABLE -> selected_task = TASK_01;
        :: task_status[TASK_02] == AVAILABLE -> selected_task = TASK_02;
        :: else -> break;
        fi;

        /* 1. CLAIM */
        tm_reply[rid] = REPLY_NONE;
        printf("Robot %d requests Task_%d\n", rid, selected_task + 1);
        tm_request ! EV_CLAIM, rid, selected_task;

        /* Wait for Task Manager response */
        (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);

        if
        /* Claim rejected */
        :: tm_reply[rid] == REPLY_REJECTED ->
            printf("Robot %d lost Task_%d; scanning again\n", rid, selected_task + 1);
            tm_reply[rid] = REPLY_NONE;
            /* Loop back and select another AVAILABLE task */

        /* Claim accepted */
        :: tm_reply[rid] == REPLY_OK ->
            printf(
                "Robot %d accepted Task_%d\n",
                rid, selected_task + 1
            );
            tm_reply[rid] = REPLY_NONE;

            /* 2. START */
            /* Actual Robot calculates its path here */
            robot_state[rid] = MOVE_TO_SHELF;
            tm_reply[rid] = REPLY_NONE;
            tm_request ! EV_START, rid, selected_task;

            (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);
            assert(tm_reply[rid] == REPLY_OK);
            tm_reply[rid] = REPLY_NONE;

            /* 3. MOCK TASK EXECUTION */
            /* Actual movement belongs to Robot + TC */
            robot_state[rid] = PICKING;
            robot_state[rid] = MOVE_TO_STATION;
            robot_state[rid] = DELIVERING;

            /* 4. COMPLETE */
            tm_reply[rid] = REPLY_NONE;
            tm_request ! EV_COMPLETE, rid, selected_task;

            (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);
            assert(tm_reply[rid] == REPLY_OK);
            tm_reply[rid] = REPLY_NONE;

            /* 5. DUPLICATE COMPLETE TEST */
            /*
             * Send COMPLETE again.
             * The task is already COMPLETED.
             * Task Manager must reject this request.
             */

            tm_request ! EV_COMPLETE, rid, selected_task;
            
            (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);
            assert(tm_reply[rid] == REPLY_REJECTED);
            tm_reply[rid] = REPLY_NONE;

            /* 6. RETURN TO ROBOT START */
            robot_state[rid] = RETURNING_TO_START;
            robot_state[rid] = IDLE;
        fi
    od;
    done_count++;
}

init {
    byte i;
    atomic {
        /* Initialize Robots */
        i = 0;
        do
        :: i < N_ROBOTS ->
            robot_state[i] = IDLE;
            tm_reply[i] = REPLY_NONE;
            i++;
        :: else ->
            break;
        od;

        /* Initialize Tasks */
        i = 0;
        do
        :: i < N_TASKS ->
            task_status[i] = AVAILABLE;
            task_owner[i] = NO_ROBOT;
            i++;
        :: else -> break;
        od;

        /* Start */
        run TaskManager();

        run TestRobot(0);
        run TestRobot(1);
        run TestRobot(2);
    }

    /* Wait until all test Robots finish */
    (done_count == N_ROBOTS);

    /* Both tasks must be completed */
    assert(task_status[TASK_01] == COMPLETED);
    assert(task_status[TASK_02] == COMPLETED);

    /* Both tasks must have valid owners */
    assert(task_owner[TASK_01] < N_ROBOTS);
    assert(task_owner[TASK_02] < N_ROBOTS);
}