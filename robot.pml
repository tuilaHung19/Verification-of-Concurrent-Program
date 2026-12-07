#ifndef ROBOT_PML
#define ROBOT_PML

/* ================================================================
 * AUTONOMOUS MOBILE ROBOT
 * - claims a task while IDLE at its own Robot Start cell
 * - computes one reverse-BFS distance map per destination leg
 * - reuses that map for every one-cell movement step
 * - publishes pending_next, negotiates locally, then commits
 * - does not dynamically re-route or backtrack
 * ================================================================ */

/* Build a complete distance map from goal using the shared scratch queue.
 * dist_map[] belongs to the calling Robot; bfs_queue[] is shared. This
 * d_step is one indivisible PROMELA transition, so another Robot cannot
 * overwrite the queue during this BFS execution. */
inline build_distance_map(goal_cell) {
    d_step {
        i = 0;
        do
        :: (i < NUM_CELLS) ->
            dist_map[i] = NO_CELL;
            i++
        :: else -> break
        od;

        assert(WALKABLE_FOR(rid,goal_cell));
        head = 0;
        tail = 1;
        bfs_queue[0] = goal_cell;
        dist_map[goal_cell] = 0;

        do
        :: (head < tail) ->
            cur_cell = bfs_queue[head];
            head++;
            d = 0;
            do
            :: (d < 4) ->
                next_cell(cur_cell,d,neighbor);
                if
                :: (neighbor != NO_CELL && WALKABLE_FOR(rid,neighbor) && dist_map[neighbor] == NO_CELL) ->
                    dist_map[neighbor] = dist_map[cur_cell] + 1;
                    bfs_queue[tail] = neighbor;
                    tail++
                :: else -> skip
                fi;
                d++
            :: else -> break
            od
        :: else -> break
        od;

        assert(tail <= NUM_CELLS);
        assert(dist_map[robot_pos[rid]] != NO_CELL)
    }
}

/* Select the adjacent walkable cell with the smallest BFS distance.
 * This reads the existing map and never runs BFS again. */
inline get_next_from_map(rid, current_cell, goal_cell, out_next, out_dist) {
    d_step {
        if
        :: (current_cell == goal_cell) ->
            out_next = NO_CELL;
            out_dist = 0
        :: else ->
            out_dist = dist_map[current_cell];
            best_neighbor = NO_CELL;
            best_dist = NO_CELL;
            d = 0;
            do
            :: (d < 4) ->
                next_cell(current_cell,d,neighbor);
                if
                :: (neighbor != NO_CELL && WALKABLE_FOR(rid,neighbor) &&
                    (dist_map[neighbor] < best_dist ||
                     (dist_map[neighbor] == best_dist &&
                      IS_START_CELL(best_neighbor) && best_neighbor != HOME_CELL(rid) &&
                      (!IS_START_CELL(neighbor) || neighbor == HOME_CELL(rid))))) ->
                    best_dist = dist_map[neighbor];
                    best_neighbor = neighbor
                :: else -> skip
                fi;
                d++
            :: else -> break
            od;
            assert(best_neighbor != NO_CELL);
            assert(best_dist < dist_map[current_cell]);
            out_next = best_neighbor
        fi
    }
}

proctype Robot(byte rid)
{
    byte my_task = NO_TASK;
    byte goal_cell = NO_CELL;
    byte selected_task = NO_TASK;
    byte scan_tid = 0;
    byte next_pos = NO_CELL;
    byte next_dist = 0;

    /* Local BFS output map. */
    byte dist_map[NUM_CELLS];

    /* Scratch variables referenced by the BFS / P2P inlines. */
    byte i, j, d, head, tail, cur_cell, neighbor;
    byte best_neighbor, best_dist;
    bool allowed;

    assert(rid < NUM_ROBOTS);
    assert(robot_pos[rid] == HOME_CELL(rid));

    do
    :: true ->
        /* ======================== REPORT ======================== */
        (turn_phase == PHASE_REPORT);

        /* Task lifecycle actions happen only at a turn boundary. */
        if
        /* Idle Robot: try the first task still published as AVAILABLE. */
        :: (robot_state[rid] == IDLE) ->
            assert(robot_pos[rid] == HOME_CELL(rid));
            selected_task = NO_TASK;
            scan_tid = 0;
            do
            :: (scan_tid < NUM_TASKS) ->
                if
                :: (selected_task == NO_TASK &&
                    task_status[scan_tid] == AVAILABLE &&
                    task_owner[scan_tid] == NO_ROBOT) ->
                    selected_task = scan_tid
                :: else -> skip
                fi;
                scan_tid++
            :: else -> break
            od;

            if
            :: (selected_task != NO_TASK) ->
                atomic {
                    tm_reply[rid] = REPLY_NONE;
                    tm_request!EV_CLAIM,rid,selected_task
                };

                do
                :: (tm_reply[rid] == REPLY_OK) -> break
                :: (tm_reply[rid] == REPLY_REJECTED) -> break
                od;

                if
                :: (tm_reply[rid] == REPLY_OK) ->
                    my_task = selected_task;
                    goal_cell = PICK_CELL(my_task);
                    robot_state[rid] = MOVE_TO_SHELF;
                    /* Plan first, then notify the Task Manager that execution starts. */
                    build_distance_map(goal_cell);
                    rem_dist[rid] = dist_map[robot_pos[rid]];
                    atomic {
                        tm_reply[rid] = REPLY_NONE;
                        tm_request!EV_START,rid,my_task
                    };
                    do
                    :: (tm_reply[rid] == REPLY_OK) -> break
                    :: (tm_reply[rid] == REPLY_REJECTED) -> break
                    od;
                    assert(tm_reply[rid] == REPLY_OK);
                    tm_reply[rid] = REPLY_NONE
                :: else ->
                    tm_reply[rid] = REPLY_NONE
                fi
            :: else -> skip
            fi

        /* After picking, compute a static path to the Picking Station. */
        :: (robot_state[rid] == PICKING) ->
            assert(my_task != NO_TASK);
            assert(robot_pos[rid] == PICK_CELL(my_task));
            goal_cell = CELL_STATION;
            robot_state[rid] = MOVE_TO_STATION;
            build_distance_map(goal_cell);
            rem_dist[rid] = dist_map[robot_pos[rid]]

        /* At the Picking Station, complete the task and plan the return leg. */
        :: (robot_state[rid] == DELIVERING) ->
            assert(my_task != NO_TASK);
            assert(robot_pos[rid] == CELL_STATION);
            atomic {
                tm_reply[rid] = REPLY_NONE;
                tm_request!EV_COMPLETE,rid,my_task
            };
            do
            :: (tm_reply[rid] == REPLY_OK) -> break
            :: (tm_reply[rid] == REPLY_REJECTED) -> break
            od;
            assert(tm_reply[rid] == REPLY_OK);
            tm_reply[rid] = REPLY_NONE;

            goal_cell = HOME_CELL(rid);
            robot_state[rid] = RETURNING_TO_START;
            build_distance_map(goal_cell);
            rem_dist[rid] = dist_map[robot_pos[rid]]

        :: else -> skip
        fi;

        /* Publish this turn's intention. Stationary robots use NO_CELL. */
        if
        :: IS_TRAVELLING(rid) ->
            get_next_from_map(rid,robot_pos[rid],goal_cell,next_pos,next_dist);
            pending_next[rid] = next_pos;
            rem_dist[rid] = next_dist
        :: else ->
            pending_next[rid] = NO_CELL;
            rem_dist[rid] = 0
        fi;
        robot_next[rid] = robot_pos[rid];

        sync_phase(PHASE_REPORT,PHASE_NEGOTIATE);

        /* ======================= NEGOTIATE ====================== */
        (turn_phase == PHASE_NEGOTIATE);
        if
        :: IS_ACTIVE_MOVING(rid) ->
            p2p_can_move(rid,robot_pos[rid],pending_next[rid],allowed);
            if
            :: allowed -> robot_next[rid] = pending_next[rid]
            :: else -> robot_next[rid] = robot_pos[rid]
            fi
        :: else ->
            robot_next[rid] = robot_pos[rid]
        fi;

        sync_negotiate();

        /* ========================= COMMIT ======================== */
        (turn_phase == PHASE_COMMIT);
        if
        :: IS_ACTIVE_MOVING(rid) ->
            if
            :: (robot_next[rid] != robot_pos[rid]) ->
                env_move(rid,robot_pos[rid],robot_next[rid]);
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
                        my_task = NO_TASK;
                        goal_cell = NO_CELL
                    :: else -> skip
                    fi
                :: else ->
                    rem_dist[rid] = dist_map[robot_pos[rid]]
                fi
            :: else ->
                /* The movement request was denied.
                Keep it pending until the next REPORT phase. */
                robot_next[rid] = robot_pos[rid];
                skip
            fi
        :: else ->
            pending_next[rid] = NO_CELL;
            robot_next[rid] = robot_pos[rid]
        fi;

        sync_commit()
    od
}

#endif
