#ifndef PROPERTIES_PML
#define PROPERTIES_PML

/* ================================================================
 * FORMAL PROPERTIES — one consolidated file
 * Explicitly instantiated for the current 3-robot / 2-task model.
 * Each claim is selected separately with pan -N <claim_name>.
 * Use run_all_properties.bat or run_all_properties.sh to check all claims.
 * ================================================================ */

/* P01 — Collision Avoidance: unique current positions and no approved swaps. */
#define P01_NO_SHARED_CELL ( \
    (robot_pos[0] != robot_pos[1]) && \
    (robot_pos[0] != robot_pos[2]) && \
    (robot_pos[1] != robot_pos[2]) \
)

#define P01_NO_APPROVED_SWAP ( \
    !((robot_next[0] == robot_pos[1]) && (robot_next[1] == robot_pos[0])) && \
    !((robot_next[0] == robot_pos[2]) && (robot_next[2] == robot_pos[0])) && \
    !((robot_next[1] == robot_pos[2]) && (robot_next[2] == robot_pos[1])) \
)

ltl p01_collision_avoidance {
    [] (!system_ready || (P01_NO_SHARED_CELL && P01_NO_APPROVED_SWAP))
}

/* P02 — Task Uniqueness: a task is accepted at most once. */
ltl p02_task01_unique {
    [] (!system_ready || assignment_count[TASK_01] <= 1)
}

ltl p02_task02_unique {
    [] (!system_ready || assignment_count[TASK_02] <= 1)
}

/* P03 — Mutual Exclusion and Aisle Safety. */
#define P03_ALL_WALKABLE ( \
    WALKABLE(robot_pos[0]) && WALKABLE(robot_pos[1]) && WALKABLE(robot_pos[2]) \
)

#define P03_STATION_CAPACITY ( \
    !((robot_pos[0] == CELL_STATION) && (robot_pos[1] == CELL_STATION)) && \
    !((robot_pos[0] == CELL_STATION) && (robot_pos[2] == CELL_STATION)) && \
    !((robot_pos[1] == CELL_STATION) && (robot_pos[2] == CELL_STATION)) \
)

#define P03_AISLE_DIR_VALID ( \
    (!IN_AISLE(robot_pos[0]) || robot_dir[0] != AISLE_FREE) && \
    (!IN_AISLE(robot_pos[1]) || robot_dir[1] != AISLE_FREE) && \
    (!IN_AISLE(robot_pos[2]) || robot_dir[2] != AISLE_FREE) \
)

#define P03_NO_OPPOSING_AISLE_DIRECTIONS ( \
    (!IN_AISLE(robot_pos[0]) || !IN_AISLE(robot_pos[1]) || robot_dir[0] == robot_dir[1]) && \
    (!IN_AISLE(robot_pos[0]) || !IN_AISLE(robot_pos[2]) || robot_dir[0] == robot_dir[2]) && \
    (!IN_AISLE(robot_pos[1]) || !IN_AISLE(robot_pos[2]) || robot_dir[1] == robot_dir[2]) \
)

ltl p03_mutual_exclusion_aisle_safety {
    [] (!system_ready || (P01_NO_SHARED_CELL && P03_ALL_WALKABLE &&
        P03_STATION_CAPACITY && P03_AISLE_DIR_VALID &&
        P03_NO_OPPOSING_AISLE_DIRECTIONS))
}

/* P04 — Stall Arbitration: a stalled active request is eventually marked
 * as handled by TC. It proves intervention, not guaranteed deadlock recovery. */
ltl p04_tc_intervention_r0 {
    [] ((system_ready && IS_ACTIVE_MOVING(0) && wait_count[0] >= STALL_THRESHOLD) -> <> stall_triggered[0])
}

ltl p04_tc_intervention_r1 {
    [] ((system_ready && IS_ACTIVE_MOVING(1) && wait_count[1] >= STALL_THRESHOLD) -> <> stall_triggered[1])
}

ltl p04_tc_intervention_r2 {
    [] ((system_ready && IS_ACTIVE_MOVING(2) && wait_count[2] >= STALL_THRESHOLD) -> <> stall_triggered[2])
}

/* P05 — Task Liveness: every accepted task eventually completes. */
ltl p05_task01 {
    [] ((system_ready && ((task_status[TASK_01] == ASSIGNED) ||
         (task_status[TASK_01] == IN_PROGRESS))) ->
        <> (task_status[TASK_01] == COMPLETED))
}

ltl p05_task02 {
    [] ((system_ready && ((task_status[TASK_02] == ASSIGNED) ||
         (task_status[TASK_02] == IN_PROGRESS))) ->
        <> (task_status[TASK_02] == COMPLETED))
}

/* P06 — Starvation Freedom: a Robot that has waited for a move eventually
 * moves (wait_count resets) or ceases to be an active mover. Assumes fair
 * scheduling and eventual release of occupied cells. */
ltl p06_starvation_free_r0 {
    [] ((system_ready &&
         IS_TRAVELLING(0) &&
         wait_count[0] > 0) ->
        <> ((wait_count[0] == 0) ||
            !IS_TRAVELLING(0)))
}

ltl p06_starvation_free_r1 {
    [] ((system_ready &&
         IS_TRAVELLING(1) &&
         wait_count[1] > 0) ->
        <> ((wait_count[1] == 0) ||
            !IS_TRAVELLING(1)))
}

ltl p06_starvation_free_r2 {
    [] ((system_ready &&
         IS_TRAVELLING(2) &&
         wait_count[2] > 0) ->
        <> ((wait_count[2] == 0) ||
            !IS_TRAVELLING(2)))
}

/* P07 — Exactly-once completion: count at most one and COMPLETED is terminal. */
ltl p07_task01_count {
    [] (!system_ready || completed_count[TASK_01] <= 1)
}

ltl p07_task02_count {
    [] (!system_ready || completed_count[TASK_02] <= 1)
}

ltl p07_task01_terminal {
    [] ((system_ready && task_status[TASK_01] == COMPLETED) ->
        [] (task_status[TASK_01] == COMPLETED))
}

ltl p07_task02_terminal {
    [] ((system_ready && task_status[TASK_02] == COMPLETED) ->
        [] (task_status[TASK_02] == COMPLETED))
}


/* P08 — Shared Transit Network Exclusivity.
 * A Robot may occupy any intermediate transit cell only while holding the
 * unique reservation. Home and picking cells are safe terminal locations. */
#define P08_TRANSIT_OWNER_VALID ( \
    ((transit_owner == NO_ROBOT) || (transit_owner < NUM_ROBOTS)) && \
    (!IN_TRANSIT_ZONE(robot_pos[0]) || transit_owner == 0) && \
    (!IN_TRANSIT_ZONE(robot_pos[1]) || transit_owner == 1) && \
    (!IN_TRANSIT_ZONE(robot_pos[2]) || transit_owner == 2) \
)

ltl p08_shared_transit_zone_exclusive {
    [] (!system_ready || P08_TRANSIT_OWNER_VALID)
}

/* R01 — After delivery, each Robot eventually parks at its own start cell. */
#define AT_START_IDLE(rid) ((robot_state[rid] == IDLE) && (robot_pos[rid] == HOME_CELL(rid)))

ltl r01_return_to_start_r0 {
    [] ((system_ready && robot_state[0] == RETURNING_TO_START) -> <> AT_START_IDLE(0))
}

ltl r01_return_to_start_r1 {
    [] ((system_ready && robot_state[1] == RETURNING_TO_START) -> <> AT_START_IDLE(1))
}

ltl r01_return_to_start_r2 {
    [] ((system_ready && robot_state[2] == RETURNING_TO_START) -> <> AT_START_IDLE(2))
}

#endif
