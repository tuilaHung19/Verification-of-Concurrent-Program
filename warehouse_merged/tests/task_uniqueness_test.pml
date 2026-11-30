/*
 * P02 test using Hung's real TaskManager (no stub).
 * Each mock robot sends one claim for one nondeterministically selected task.
 */
#include "../common.pml"
#include "../task_protocol.pml"
#include "../task_manager.pml"
#include "../properties/task_uniqueness_properties.pml"

byte finished_count = 0;

proctype ClaimOnlyRobot(byte rid)
{
    byte tid;

    if
    :: task_status[TASK_01] == AVAILABLE -> tid = TASK_01
    :: task_status[TASK_02] == AVAILABLE -> tid = TASK_02
    :: else -> tid = NO_TASK
    fi;

    if
    :: tid != NO_TASK ->
        tm_reply[rid] = REPLY_NONE;
        tm_request!EV_CLAIM, rid, tid;
        (tm_reply[rid] == REPLY_OK || tm_reply[rid] == REPLY_REJECTED);

        if
        :: tm_reply[rid] == REPLY_OK ->
            robot_state[rid] = MOVE_TO_SHELF;
            assert(task_owner[tid] == rid)
        :: tm_reply[rid] == REPLY_REJECTED -> skip
        fi
    :: else -> skip
    fi;

    finished_count++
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
            run ClaimOnlyRobot(i);
            i++
        :: else -> break
        od
    }

    (finished_count == NUM_ROBOTS);
    assert(assignment_count[TASK_01] <= 1);
    assert(assignment_count[TASK_02] <= 1)
}
