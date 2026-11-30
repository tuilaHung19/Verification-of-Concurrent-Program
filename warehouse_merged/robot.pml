/*
 * robot.pml
 * Autonomous Warehouse Robot (AMR) process and coordination logic.
 * Updated for the 8x4 (32-cell) environment.pml where the caller updates
 * robot_pos[rid] after env_move().
 */

#ifndef ROBOT_PML
#define ROBOT_PML

/* Shared barrier counter for synchronous turn-based execution across NUM_ROBOTS */
byte turn_ready_count = 0;

/* Each robot's assigned home parking cell in ROBOT START (0, 8, 16) */
byte home_cell[NUM_ROBOTS];

/*
 * Deterministic static shortest-path planner (reverse BFS from goal_cell).
 */
inline plan_static_step(start_cell, goal_cell, out_next, out_dist) {
    d_step {
        for (i : 0 .. NUM_CELLS-1) {
            dist_map[i] = NO_CELL
        }

        if
        :: (start_cell == goal_cell) ->
            out_next = NO_CELL;
            out_dist = 0
        :: else ->
            dist_map[goal_cell] = 0;
            bfs_q[0] = goal_cell;
            head = 0;
            tail = 1;

            do
            :: (head < tail) ->
                cur_c = bfs_q[head];
                head++;
                for (d : 0 .. 3) {
                    nb = NEXT(cur_c, d);
                    if
                    :: (nb != NO_CELL) ->
                        if
                        :: (WALKABLE(nb) && dist_map[nb] == NO_CELL) ->
                            dist_map[nb] = dist_map[cur_c] + 1;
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
        :: (cur_cell == goal_cell) ->
            out_next = NO_CELL;
            out_dist = 0
        :: else ->
            out_dist = dist_map[cur_cell];
            best_nb = NO_CELL;
            best_d = NO_CELL;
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

        if
        :: (!WALKABLE(tgt_c) || !ADJ(cur_c, tgt_c) || !AISLE_OK(cur_c, tgt_c)) ->
            can_move = false
        :: else -> skip
        fi;

        if
        :: can_move ->
            for (j : 0 .. NUM_ROBOTS-1) {
                if
                :: (j != rid) ->
                    /* Cell occupancy check (A03 / FR09) */
                    if
                    :: (robot_pos[j] == tgt_c &&
                        (robot_next[j] == tgt_c || robot_next[j] == NO_CELL)) ->
                        can_move = false
                    :: else -> skip
                    fi;

                    /* Direct position swap / opposite-edge traversal check (P01) */
                    if
                    :: (robot_pos[j] == tgt_c &&
                        (pending_next[j] == cur_c || robot_next[j] == cur_c)) ->
                        can_move = false
                    :: else -> skip
                    fi;

                    /* Same target cell contention (A05 priority) */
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
                    if
                    :: (IN_AISLE(tgt_c) && !IN_AISLE(cur_c) &&
                        pending_next[j] != NO_CELL &&
                        IN_AISLE(pending_next[j]) && !IN_AISLE(robot_pos[j])) ->
                        if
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
inline sync_phase(curr_p, next_p) {
    atomic {
        (turn_phase == curr_p);
        turn_ready_count++;
        if
        :: (turn_ready_count == NUM_ROBOTS) ->
            turn_ready_count = 0;
            turn_phase = next_p
        :: else -> skip
        fi
    };
    (turn_phase != curr_p)
}

/*
 * Autonomous Robot Process (FR02 - FR09)
 */
proctype Robot(byte rid)
{
    byte my_task = NO_TASK;
    byte goal_cell = NO_CELL;
    bool need_plan = false;
    byte cand_tid;

    byte dist_map[NUM_CELLS];
    byte bfs_q[NUM_CELLS];
    byte i, j, d, head, tail, cur_c, nb, best_nb, best_d;
    byte next_c, rem_d;
    bool can_move;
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
            :: (robot_state[rid] == IDLE) ->
                assert(robot_pos[rid] == home_cell[rid]);
                task_claimed = false;
                my_task = NO_TASK;
                for (cand_tid : 0 .. NUM_TASKS-1) {
                    if
                    :: (!task_claimed &&
                        task_status[cand_tid] == AVAILABLE &&
                        task_owner[cand_tid] == NO_ROBOT) ->
                        tm_reply[rid] = REPLY_NONE;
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

        if
        :: (robot_state[rid] == IDLE && task_claimed) ->
            (tm_reply[rid] != REPLY_NONE);
            atomic {
                if
                :: (tm_reply[rid] == REPLY_OK) ->
                    goal_cell = task_shelf_cell[my_task];
                    robot_state[rid] = MOVE_TO_SHELF;
                    need_plan = true;
                    wait_count[rid] = 0;

                    tm_reply[rid] = REPLY_NONE;
                    tm_request!EV_START, rid, my_task
                :: else ->
                    my_task = NO_TASK
                fi
            };
            if
            :: (robot_state[rid] == MOVE_TO_SHELF) ->
                (tm_reply[rid] == REPLY_OK)
            :: else -> skip
            fi
        :: else -> skip
        fi;

        if
        :: need_plan ->
            plan_static_step(robot_pos[rid], goal_cell, next_c, rem_d);
            atomic {
                need_plan = false;
                rem_dist[rid] = rem_d;
                pending_next[rid] = next_c;
                robot_next[rid] = robot_pos[rid]
            }
        :: else ->
            atomic {
                if
                :: (robot_state[rid] == MOVE_TO_SHELF ||
                    robot_state[rid] == MOVE_TO_STATION ||
                    robot_state[rid] == RETURNING_TO_START) ->
                    get_static_next(robot_pos[rid], goal_cell, next_c, rem_d);
                    rem_dist[rid] = rem_d;
                    pending_next[rid] = next_c;
                    robot_next[rid] = robot_pos[rid]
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
                if
                :: can_move ->
                    robot_next[rid] = pending_next[rid]
                :: else ->
                    robot_next[rid] = robot_pos[rid]
                fi
            }
        :: else ->
            atomic {
                robot_next[rid] = robot_pos[rid]
            }
        fi;

        sync_phase(PHASE_NEGOTIATE, PHASE_FALLBACK);

        /* ================================================================
         * PHASE 3: PHASE_FALLBACK
         * ================================================================ */
        (turn_phase == PHASE_COMMIT);

        /* ================================================================
         * PHASE 4: PHASE_COMMIT
         * ================================================================ */
        atomic {
            if
            :: IS_ACTIVE_MOVING(rid) ->
                if
                :: (robot_next[rid] != robot_pos[rid] &&
                    robot_next[rid] != NO_CELL &&
                    MOVE_ALLOWED(robot_pos[rid], robot_next[rid])) ->

                    env_move(rid, robot_pos[rid], robot_next[rid]);
                    robot_pos[rid] = robot_next[rid];
                    wait_count[rid] = 0;
                    pending_next[rid] = NO_CELL;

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

            :: (robot_state[rid] == PICKING) ->
                assert(robot_pos[rid] == task_shelf_cell[my_task]);
                goal_cell = CELL_STATION;
                robot_state[rid] = MOVE_TO_STATION;
                need_plan = true;
                wait_count[rid] = 0

            :: (robot_state[rid] == DELIVERING) ->
                assert(robot_pos[rid] == CELL_STATION);
                tm_reply[rid] = REPLY_NONE;
                tm_request!EV_COMPLETE, rid, my_task

            :: else ->
                skip
            fi
        };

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

        sync_phase(PHASE_COMMIT, PHASE_REPORT)
    od
}

#endif