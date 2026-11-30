/* task_manager.pml
 * TC changes task_status[] and task_owner[], not choose a robot or assign tasks proactively.
 * Robots choose a task and send EV_CLAIM; first valid request processed wins. (FIFO)
 */

proctype TaskManager() {
    mtype event;
    byte rid;
    byte tid;

end_manager:
    do
    :: tm_request ? event, rid, tid ->
        if
        :: event == EV_CLAIM -> // Robot asks to reserve one AVAILABLE task.
            atomic {
                if
                :: (task_status[tid] == AVAILABLE &&
                    task_owner[tid] == NO_ROBOT &&
                    robot_state[rid] == IDLE) ->
                        
                        task_status[tid] = ASSIGNED;
                        task_owner[tid] = rid;
                        tm_reply[rid] = REPLY_OK;
                        printf("TM: Robot %d claimed Task_%d\n", rid, tid + 1);

                :: else ->
                    tm_reply[rid] = REPLY_REJECTED;
                    printf("TM: Robot %d claim for Task_%d rejected\n", rid, tid + 1);
                fi
            }

        :: event == EV_START -> // Robot has computed its route and is starting to execute the task
            atomic {
                if
                :: (task_status[tid] == ASSIGNED &&
                    task_owner[tid] == rid &&
                    robot_state[rid] == MOVE_TO_SHELF) ->

                        task_status[tid] = IN_PROGRESS;
                        tm_reply[rid] = REPLY_OK;
                        printf("TM: Task_%d is IN_PROGRESS\n", tid + 1);

                :: else ->
                    tm_reply[rid] = REPLY_REJECTED;
                    printf("TM: START from Robot %d for Task_%d rejected\n", rid, tid + 1);
                fi
            }

        :: event == EV_COMPLETE -> // Robot has finished delivery
            atomic {
                if
                :: (task_status[tid] == IN_PROGRESS &&
                    task_owner[tid] == rid &&
                    robot_state[rid] == DELIVERING) ->

                        task_status[tid] = COMPLETED;
                        tm_reply[rid] = REPLY_OK;
                        printf("TM: Task_%d completed by Robot %d\n", tid + 1, rid);

                :: else ->
                    tm_reply[rid] = REPLY_REJECTED;
                    printf("TM: COMPLETE from Robot %d for Task_%d rejected\n", rid, tid + 1);
                fi
            }

        :: else ->
            assert(0);
        fi
    od
}
