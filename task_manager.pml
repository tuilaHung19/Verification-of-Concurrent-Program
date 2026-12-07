#ifndef TASK_MANAGER_PML
#define TASK_MANAGER_PML

/* ================================================================
 * TASK MANAGER
 * Receives {event, robot_id, task_id} through tm_request.
 * It is the only writer of task_status[], task_owner[], and task counters.
 * ================================================================ */

proctype TaskManager()
{
    mtype event;
    byte rid;
    byte tid;

    do
    :: tm_request?event,rid,tid ->
        if
        :: (rid < NUM_ROBOTS && tid < NUM_TASKS) ->
            if
            /* EV_CLAIM: first valid claim wins. */
            :: (event == EV_CLAIM) ->
                atomic {
                    if
                    :: (task_status[tid] == AVAILABLE &&
                        task_owner[tid] == NO_ROBOT &&
                        robot_state[rid] == IDLE &&
                        robot_pos[rid] == HOME_CELL(rid)) ->
                        assert(assignment_count[tid] == 0);
                        task_status[tid] = ASSIGNED;
                        task_owner[tid] = rid;
                        assignment_count[tid]++;
                        tm_reply[rid] = REPLY_OK
                    :: else ->
                        tm_reply[rid] = REPLY_REJECTED
                    fi
                }

            /* EV_START: Robot has already computed the static BFS map. */
            :: (event == EV_START) ->
                atomic {
                    if
                    :: (task_status[tid] == ASSIGNED &&
                        task_owner[tid] == rid &&
                        robot_state[rid] == MOVE_TO_SHELF) ->
                        task_status[tid] = IN_PROGRESS;
                        tm_reply[rid] = REPLY_OK
                    :: else ->
                        tm_reply[rid] = REPLY_REJECTED
                    fi
                }

            /* EV_COMPLETE: Robot is physically at the single Picking Station. */
            :: (event == EV_COMPLETE) ->
                atomic {
                    if
                    :: (task_status[tid] == IN_PROGRESS &&
                        task_owner[tid] == rid &&
                        robot_state[rid] == DELIVERING &&
                        robot_pos[rid] == CELL_STATION) ->
                        assert(completed_count[tid] == 0);
                        completed_count[tid]++;
                        task_status[tid] = COMPLETED;
                        tm_reply[rid] = REPLY_OK
                    :: else ->
                        tm_reply[rid] = REPLY_REJECTED
                    fi
                }

            :: else -> assert(0)
            fi
        :: else -> assert(0)
        fi
    od
}

#endif
