/*
 * robot.pml
 * Autonomous Warehouse Robot (AMR) process and coordination logic.
 * Updated for the 8x4 (32-cell) environment.pml where the caller updates
 * robot_pos[rid] after env_move().
 */

#ifndef ROBOT_PML
#define ROBOT_PML

#define HAS_ANY_STALL ( \
    (IS_ACTIVE_MOVING(0) && wait_count[0] >= STALL_THRESHOLD) || \
    (IS_ACTIVE_MOVING(1) && wait_count[1] >= STALL_THRESHOLD) || \
    (IS_ACTIVE_MOVING(2) && wait_count[2] >= STALL_THRESHOLD) \
)

/* Shared barrier counter for synchronous turn-based execution across NUM_ROBOTS */
// important
byte turn_ready_count = 0;

/* Each robot's assigned home parking cell in ROBOT START (0, 8, 16) */
byte home_cell[NUM_ROBOTS];

/*
 * Deterministic static shortest-path planner (reverse BFS from goal_cell).
 */
inline plan_static_step(start_cell, goal_cell, out_next, out_dist) {
    // atomic
    d_step {
        // set cell value to INF/NO_CELL
        for (i : 0 .. NUM_CELLS-1) {
            dist_map[i] = NO_CELL
        }
        // if reach goal cell, no more distance or next move
        if
        :: (start_cell == goal_cell) ->
            out_next = NO_CELL;
            out_dist = 0
        // otherwise, start calculating from the goal cell
        :: else ->
            dist_map[goal_cell] = 0;
            bfs_q[0] = goal_cell;
            // queue imitation variables
            head = 0;
            tail = 1;

            do
            :: (head < tail) ->
                // current cell is the current head index of bfs_q
                cur_c = bfs_q[head];
                // move to next cell
                head++;
                // examine 4 directions
                for (d : 0 .. 3) {
                    // see logic from environment.pml for direction
                    nb = NEXT(cur_c, d);
                    if
                    // if a valid cell
                    :: (nb != NO_CELL) ->
                        if
                        // if such valid cell is walkable and not assigned any value
                        :: (WALKABLE(nb) && dist_map[nb] == NO_CELL) ->
                            // that neighbor has value of current + 1
                            dist_map[nb] = dist_map[cur_c] + 1;
                            // store the cell to bfs_q
                            bfs_q[tail] = nb;
                            tail++
                        :: else -> skip
                        fi
                    :: else -> skip
                    fi
                }
            :: else -> break
            od;

            assert(dist_map[start_cell] != NO_CELL);
            out_dist = dist_map[start_cell];

            // scanning best neighbor out of 4 cells to start
            best_nb = NO_CELL;
            best_d = NO_CELL;
            for (d : 0 .. 3) {
                nb = NEXT(start_cell, d);
                if
                :: (nb != NO_CELL) ->
                    if
                    :: (WALKABLE(nb) && dist_map[nb] < best_d) ->
                        best_d = dist_map[nb];
                        best_nb = nb
                    :: else -> skip
                    fi
                :: else -> skip
                fi
            }
            assert(best_nb != NO_CELL);
            out_next = best_nb
        fi
    }
}

/*
 * Advance one step along the precomputed static distance gradient (dist_map[])
 * without re-planning or backtracking (FR05, A02).
 */
inline get_static_next(cur_cell, goal_cell, out_next, out_dist) {
    d_step {
        if
        // goal cell reached
        :: (cur_cell == goal_cell) ->
            out_next = NO_CELL;
            out_dist = 0
        // searching best neighbor to move
        :: else ->
            out_dist = dist_map[cur_cell];
            best_nb = NO_CELL;
            best_d = NO_CELL;
            // out of the neighbors, select the least value
            // if tie happens, both lead to the path of the same value
            for (d : 0 .. 3) {
                nb = NEXT(cur_cell, d);
                if
                :: (nb != NO_CELL) ->
                    if
                    :: (WALKABLE(nb) && dist_map[nb] < best_d) ->
                        best_d = dist_map[nb];
                        best_nb = nb
                    :: else -> skip
                    fi
                :: else -> skip
                fi
            }
            assert(best_nb != NO_CELL);
            out_next = best_nb
        fi
    }
}

/*
 * Local P2P conflict check for robot rid attempting to move from cur_c to tgt_c.
 */
inline evaluate_p2p_move(rid, cur_c, tgt_c, can_move) {
    d_step {
        can_move = true;

        // case: skip target cell, when:
        // cannot be moved into (obstacle)
        // not adjacent to current cell
        // not satisfy aisle
        if
        :: (!WALKABLE(tgt_c) || !ADJ(cur_c, tgt_c) || !AISLE_OK(cur_c, tgt_c)) ->
            can_move = false
        :: else -> skip
        fi;

        // iterate through all other robots
        if
        :: can_move ->
            for (j : 0 .. NUM_ROBOTS-1) {
                if
                :: (j != rid) ->
                    /* Cell occupancy check (A03 / FR09) */
                    if
                    // cannot move if a robot j is in target cell
                    // and robot j either move to target cell next turn/do not go
                    :: (robot_pos[j] == tgt_c &&
                        (robot_next[j] == tgt_c || robot_next[j] == NO_CELL)) ->
                        can_move = false
                    :: else -> skip
                    fi;

                    /* Direct position swap / opposite-edge traversal check (P01) */
                    // do not allow swapping position
                    if
                    :: (robot_pos[j] == tgt_c &&
                        (pending_next[j] == cur_c || robot_next[j] == cur_c)) ->
                        can_move = false
                    :: else -> skip
                    fi;

                    /* Same target cell contention (A05 priority) */
                    // local negotiation, compare priority
                    // case: robot j has the next target the same as this robot
                    if
                    :: (pending_next[j] == tgt_c || robot_next[j] == tgt_c) ->
                        if
                        :: HAS_HIGHER_PRIORITY(j, rid) ->
                            can_move = false
                        :: else -> skip
                        fi
                    :: else -> skip
                    fi;

                    /* Simultaneous opposite-direction narrow-aisle entry check (P03 / A03) */
                    // case: this robot outside the aisle, next move of robot j is not nothing (somewhere in the aisle)
                    // and j is outside the aisle
                    if
                    :: (IN_AISLE(tgt_c) && !IN_AISLE(cur_c) &&
                        pending_next[j] != NO_CELL &&
                        IN_AISLE(pending_next[j]) && !IN_AISLE(robot_pos[j])) ->
                        if
                        // if direction is different, negotiate the entry based on priority
                        :: (ENTRY_DIR(cur_c) != ENTRY_DIR(robot_pos[j])) ->
                            if
                            :: HAS_HIGHER_PRIORITY(j, rid) ->
                                can_move = false
                            :: else -> skip
                            fi
                        :: else -> skip
                        fi
                    :: else -> skip
                    fi
                :: else -> skip
                fi
            }
        :: else -> skip
        fi
    }
}

/*
 * Synchronize all NUM_ROBOTS across turn phases.
 */
 // increment up to the number of robot - before resetting
inline sync_phase(curr_p, next_p) {
    atomic {
        // guard expression - blocking wait
        // preventing a robot counting twice
        (turn_phase == curr_p);
        turn_ready_count++;
        if
        :: (turn_ready_count == NUM_ROBOTS) ->
            turn_ready_count = 0;
            turn_phase = next_p
        :: else -> skip
        fi
    };
    // guard expression - blocking wait
    (turn_phase != curr_p)

// ignore fallback phase
inline sync_negotiate() {
    atomic {
        (turn_phase == PHASE_NEGOTIATE);
        turn_ready_count++;
        if
        :: (turn_ready_count == NUM_ROBOTS) ->
            turn_ready_count = 0;
            if
            :: HAS_ANY_STALL -> turn_phase = PHASE_FALLBACK
            :: else          -> turn_phase = PHASE_COMMIT
            fi
        :: else -> skip
        fi
    };
    (turn_phase != PHASE_NEGOTIATE)
}
}

/*
 * Autonomous Robot Process (FR02 - FR09)
 */
proctype Robot(byte rid)
{   
    // robot's task
    byte my_task = NO_TASK;
    // cell to go
    byte goal_cell = NO_CELL;
    
    bool need_plan = false;
    // candidate task id
    byte cand_tid;

    // distance array for all cells
    byte dist_map[NUM_CELLS];
    // queue for bfs
    byte bfs_q[NUM_CELLS];

    byte i, j, d, head, tail, cur_c, nb, best_nb, best_d;
    // next cell (store first step as the result of static_path_planning), remaining distance
    byte next_c, rem_d;
    // logic for robot negotiation
    bool can_move;
    // logic for task claim
    bool task_claimed;

    assert(rid < NUM_ROBOTS);
    assert(cell_type[robot_pos[rid]] == C_START);
    assert(cell_owner[robot_pos[rid]] == rid);
    home_cell[rid] = robot_pos[rid];

end_robot:
    do
    :: true ->
        /* ================================================================
         * PHASE 1: PHASE_REPORT
         * ================================================================ */
        atomic {
            (turn_phase == PHASE_REPORT);

            if
            // make sure idle robots are in the start cell
            :: (robot_state[rid] == IDLE) ->
                assert(robot_pos[rid] == home_cell[rid]);
                // reset task_claimed and task 
                task_claimed = false;
                my_task = NO_TASK;
                // logic for getting task (scanning)
                // by replying to tm_reply
                for (cand_tid : 0 .. NUM_TASKS-1) {
                    if
                    :: (!task_claimed &&
                        task_status[cand_tid] == AVAILABLE &&
                        task_owner[cand_tid] == NO_ROBOT) ->
                        tm_reply[rid] = REPLY_NONE; // default state, robot setting the REPLY_NONE as ack
                        tm_request!EV_CLAIM, rid, cand_tid;
                        my_task = cand_tid;
                        task_claimed = true;
                        break
                    :: else -> skip
                    fi
                }
            :: else -> skip
            fi
        };

        // if robot successfully claims the task
        if
        :: (robot_state[rid] == IDLE && task_claimed) ->
            (tm_reply[rid] != REPLY_NONE); // wait for a signal from task manager (only task manager can produce REPLY_OK, REPLY_REJECTED)
            atomic {
                // set values to start task, only after the tm_reply is set ok by task manager
                if
                :: (tm_reply[rid] == REPLY_OK) ->
                    goal_cell = task_shelf_cell[my_task];
                    robot_state[rid] = MOVE_TO_SHELF;
                    need_plan = true;
                    wait_count[rid] = 0;
                    // set back after receiving, as ack
                    tm_reply[rid] = REPLY_NONE;
                    tm_request!EV_START, rid, my_task
                :: else ->
                    my_task = NO_TASK
                fi
            };
            // if already on work - proceed
            if
            :: (robot_state[rid] == MOVE_TO_SHELF) ->
                (tm_reply[rid] == REPLY_OK)
            :: else -> skip
            fi
        :: else -> skip
        fi;

        // plan step to the pick cell of the corresponding task id
        if
        :: need_plan ->
            plan_static_step(robot_pos[rid], goal_cell, next_c, rem_d);
            atomic {
                // no more planning and adding value to arrays
                need_plan = false;
                // for HAS_HIGHER_PRIORITY_USAGE
                rem_dist[rid] = rem_d;
                // add the path to the array
                pending_next[rid] = next_c;
                // use current as next, for PHASE_NEGOTIATION
                robot_next[rid] = robot_pos[rid]
            }
        :: else ->
            atomic {
                // moving. get next cell
                if
                :: (robot_state[rid] == MOVE_TO_SHELF ||
                    robot_state[rid] == MOVE_TO_STATION ||
                    robot_state[rid] == RETURNING_TO_START) ->
                    get_static_next(robot_pos[rid], goal_cell, next_c, rem_d);
                    // update values
                    rem_dist[rid] = rem_d;
                    pending_next[rid] = next_c;
                    robot_next[rid] = robot_pos[rid]
                // other states of robot - requires staying at the cell
                :: else ->
                    pending_next[rid] = NO_CELL;
                    robot_next[rid] = robot_pos[rid];
                    rem_dist[rid] = 0;
                    wait_count[rid] = 0
                fi
            }
        fi;

        sync_phase(PHASE_REPORT, PHASE_NEGOTIATE);

        /* ================================================================
         * PHASE 2: PHASE_NEGOTIATE
         * ================================================================ */
        if
        :: IS_ACTIVE_MOVING(rid) ->
            evaluate_p2p_move(rid, robot_pos[rid], pending_next[rid], can_move);
            atomic {
                // if can move
                if
                :: can_move ->
                    robot_next[rid] = pending_next[rid]
                :: else ->
                    robot_next[rid] = robot_pos[rid]
                fi
            }
        :: else ->
            atomic {
            // stay at current
                robot_next[rid] = robot_pos[rid]
            }
        fi;

        sync_negotiate();

        /* ================================================================
         * PHASE 3: PHASE_FALLBACK
         * ================================================================ */
        
        // guard expression - blocking wait
        (turn_phase == PHASE_COMMIT);

        /* ================================================================
         * PHASE 4: PHASE_COMMIT
         * ================================================================ */
        atomic {
            // start moving
            if
            // if moving (some states)
            :: IS_ACTIVE_MOVING(rid) ->
                if
                :: (robot_next[rid] != robot_pos[rid] &&
                    robot_next[rid] != NO_CELL &&
                    MOVE_ALLOWED(robot_pos[rid], robot_next[rid])) ->
                    // move - from environment.pml
                    env_move(rid, robot_pos[rid], robot_next[rid]);
                    robot_pos[rid] = robot_next[rid];
                    wait_count[rid] = 0;
                    pending_next[rid] = NO_CELL;

                    // if pick cell/picking station/home is reached, change states of robots/tasks
                    if
                    :: (robot_pos[rid] == goal_cell) ->
                        rem_dist[rid] = 0;
                        if
                        :: (robot_state[rid] == MOVE_TO_SHELF) ->
                            robot_state[rid] = PICKING
                        :: (robot_state[rid] == MOVE_TO_STATION) ->
                            robot_state[rid] = DELIVERING
                        :: (robot_state[rid] == RETURNING_TO_START) ->
                            robot_state[rid] = IDLE;
                            goal_cell = NO_CELL
                        :: else -> skip
                        fi
                    // remaining distance is got from the dist_map
                    // calculated from bfs - (at the index of the current cell)
                    :: else ->
                        rem_dist[rid] = dist_map[robot_pos[rid]]
                    fi

                :: else ->
                    robot_next[rid] = robot_pos[rid];
                    if
                    :: (wait_count[rid] < 254) ->
                        wait_count[rid]++
                    :: else -> skip
                    fi
                fi

            // asserting picking at pick cell, not other places
            :: (robot_state[rid] == PICKING) ->
                assert(robot_pos[rid] == task_shelf_cell[my_task]);
                // after which we change state of tasks/robots
                goal_cell = CELL_STATION;
                robot_state[rid] = MOVE_TO_STATION;
                need_plan = true;
                wait_count[rid] = 0
            // asserting delivering at picking station, no other places
            :: (robot_state[rid] == DELIVERING) ->
                assert(robot_pos[rid] == CELL_STATION);
                // send info to task manager
                tm_reply[rid] = REPLY_NONE;
                tm_request!EV_COMPLETE, rid, my_task

            :: else ->
                skip
            fi
        };

        // acknowledgment from task_manager
        if
        :: (robot_state[rid] == DELIVERING) ->
            (tm_reply[rid] == REPLY_OK);
            atomic {
                my_task = NO_TASK;
                goal_cell = home_cell[rid];
                robot_state[rid] = RETURNING_TO_START;
                need_plan = true;
                wait_count[rid] = 0
            }
        :: else -> skip
        fi;

        // change phase back
        sync_phase(PHASE_COMMIT, PHASE_REPORT)
    od
}

#endif