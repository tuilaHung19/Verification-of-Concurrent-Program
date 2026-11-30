/*
 * task_manager.pml
 * Robots choose tasks and send EV_CLAIM. Task Manager validates the request,
 * records the owner, and returns the result through tm_reply[rid].
 */

proctype TaskManager()
{
    mtype event;
    byte rid;
    byte tid;
    byte j;
    bool robot_busy;

end_manager:
    do
    :: tm_request?event, rid, tid ->
        if
        :: (rid < NUM_ROBOTS && tid < NUM_TASKS) ->
            if

            /* 1. CLAIM */
            :: event == EV_CLAIM ->
                atomic {
                    robot_busy = false;

                    /* A robot may own at most one active task. */
                    for (j : 0 .. NUM_TASKS-1) {
                        if
                        :: (task_owner[j] == rid &&
                            (task_status[j] == ASSIGNED || task_status[j] == IN_PROGRESS)) ->
                            robot_busy = true
                        :: else -> skip
                        fi
                    }

                    if
                    :: (task_status[tid] == AVAILABLE &&
                        task_owner[tid] == NO_ROBOT &&
                        robot_state[rid] == IDLE &&
                        !robot_busy) ->

                        assert(assignment_count[tid] == 0);
                        task_status[tid] = ASSIGNED;
                        task_owner[tid] = rid;
                        assignment_count[tid]++;
                        tm_reply[rid] = REPLY_OK;

                        printf("TM: Robot %d claimed Task_%d\n", rid, tid + 1)

                    :: else ->
                        tm_reply[rid] = REPLY_REJECTED;
                        printf("TM: Robot %d claim for Task_%d rejected\n", rid, tid + 1)
                    fi
                }

            /* 2. START: Robot has calculated its route and is starting toward the shelf. */
            :: event == EV_START ->
                atomic {
                    if
                    :: (task_status[tid] == ASSIGNED &&
                        task_owner[tid] == rid &&
                        robot_state[rid] == MOVE_TO_SHELF) ->

                        task_status[tid] = IN_PROGRESS;
                        tm_reply[rid] = REPLY_OK;
                        printf("TM: Task_%d is IN_PROGRESS\n", tid + 1)

                    :: else ->
                        tm_reply[rid] = REPLY_REJECTED;
                        printf("TM: START from Robot %d for Task_%d rejected\n", rid, tid + 1)
                    fi
                }

            /* 3. COMPLETE: Robot has finished delivery and is still in DELIVERING. */
            :: event == EV_COMPLETE ->
                atomic {
                    if
                    :: (task_status[tid] == IN_PROGRESS &&
                        task_owner[tid] == rid &&
                        robot_state[rid] == DELIVERING) ->

                        assert(completed_count[tid] == 0);
                        completed_count[tid]++;
                        task_status[tid] = COMPLETED;
                        tm_reply[rid] = REPLY_OK;
                        printf("TM: Task_%d completed by Robot %d\n", tid + 1, rid)

                    :: else ->
                        tm_reply[rid] = REPLY_REJECTED;
                        printf("TM: COMPLETE from Robot %d for Task_%d rejected\n", rid, tid + 1)
                    fi
                }

            :: else ->
                assert(0)
            fi

        :: else ->
            assert(0)
        fi
    od
}
