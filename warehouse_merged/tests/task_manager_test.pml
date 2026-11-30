/*
 * Isolated Task Manager test.
 * TestRobot is a mock client; it is not An's final Robot process.
 */
#include "../common.pml"
#include "../task_protocol.pml"
#include "../task_manager.pml"
#include "../properties/task_properties.pml"

byte done_count = 0;

proctype TestRobot(byte rid)
{
    byte selected_task;

    do
    :: robot_state[rid] == IDLE ->
        /* Nondeterministically choose one currently AVAILABLE task. */
        if
        :: task_status[TASK_01] == AVAILABLE -> selected_task = TASK_01
        :: task_status[TASK_02] == AVAILABLE -> selected_task = TASK_02
        :: else -> break
        fi;

        /* CLAIM */
        tm_reply[rid] = REPLY_NONE;
        printf("Robot %d requests Task_%d\n", rid, selected_task + 1);
        tm_request!EV_CLAIM, rid, selected_task;
        (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);

        if
        :: tm_reply[rid] == REPLY_REJECTED ->
            printf("Robot %d lost Task_%d; scanning again\n", rid, selected_task + 1);
            tm_reply[rid] = REPLY_NONE

        :: tm_reply[rid] == REPLY_OK ->
            printf("Robot %d accepted Task_%d\n", rid, selected_task + 1);
            tm_reply[rid] = REPLY_NONE;

            /* START */
            robot_state[rid] = MOVE_TO_SHELF;
            tm_request!EV_START, rid, selected_task;
            (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);
            assert(tm_reply[rid] == REPLY_OK);
            tm_reply[rid] = REPLY_NONE;

            /* Mock the physical work; real path/movement belongs to Robot + TC. */
            robot_state[rid] = PICKING;
            robot_state[rid] = MOVE_TO_STATION;
            robot_state[rid] = DELIVERING;

            /* COMPLETE */
            tm_request!EV_COMPLETE, rid, selected_task;
            (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);
            assert(tm_reply[rid] == REPLY_OK);
            tm_reply[rid] = REPLY_NONE;

            /* Duplicate completion must be rejected. */
            tm_request!EV_COMPLETE, rid, selected_task;
            (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);
            assert(tm_reply[rid] == REPLY_REJECTED);
            tm_reply[rid] = REPLY_NONE;

            robot_state[rid] = RETURNING_TO_START;
            robot_state[rid] = IDLE
        fi
    od;

    done_count++
}

init
{
    byte i;
    atomic {
        i = 0;
        do
        :: i < NUM_ROBOTS ->
            robot_state[i] = IDLE;
            tm_reply[i] = REPLY_NONE;
            i++
        :: else -> break
        od;

        i = 0;
        do
        :: i < NUM_TASKS ->
            task_status[i] = AVAILABLE;
            task_owner[i] = NO_ROBOT;
            assignment_count[i] = 0;
            completed_count[i] = 0;
            i++
        :: else -> break
        od;

        run TaskManager();

        i = 0;
        do
        :: i < NUM_ROBOTS ->
            run TestRobot(i);
            i++
        :: else -> break
        od
    }

    (done_count == NUM_ROBOTS);

    assert(task_status[TASK_01] == COMPLETED);
    assert(task_status[TASK_02] == COMPLETED);
    assert(assignment_count[TASK_01] == 1);
    assert(assignment_count[TASK_02] == 1);
    assert(completed_count[TASK_01] == 1);
    assert(completed_count[TASK_02] == 1)
}
