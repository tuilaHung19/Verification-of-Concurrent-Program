/*
 * Dung's P04 and P06 properties.
 * P04 is checked as an invariant at PHASE_COMMIT by the test drivers.
 * P06 is expressed as LTL for each of the 3 robots.
 */

// requiring the inteference of Traffic coordinator
#define P04_STALL_DETECTED_ALL ( \
    ((!IS_ACTIVE_MOVING(0) || wait_count[0] < STALL_THRESHOLD || stall_triggered[0]) && \
     (!IS_ACTIVE_MOVING(1) || wait_count[1] < STALL_THRESHOLD || stall_triggered[1]) && \
     (!IS_ACTIVE_MOVING(2) || wait_count[2] < STALL_THRESHOLD || stall_triggered[2])) \
)

// separate deadlock and prolonged waiting
#define P04_NO_FALSE_STALL_ALL ( \
    ((robot_state[0] != IDLE && robot_state[0] != PICKING && robot_state[0] != DELIVERING) || !stall_triggered[0]) && \
    ((robot_state[1] != IDLE && robot_state[1] != PICKING && robot_state[1] != DELIVERING) || !stall_triggered[1]) && \
    ((robot_state[2] != IDLE && robot_state[2] != PICKING && robot_state[2] != DELIVERING) || !stall_triggered[2]) \
)

// each movement must eventually be permitted
// LTL statement meaning the NO_CELL always eventually leads to the robot's position be the pending_next
ltl p06_starvation_free_r0 {
    [] ((pending_next[0] != NO_CELL) -> <> (robot_pos[0] == pending_next[0]))
}

ltl p06_starvation_free_r1 {
    [] ((pending_next[1] != NO_CELL) -> <> (robot_pos[1] == pending_next[1]))
}

ltl p06_starvation_free_r2 {
    [] ((pending_next[2] != NO_CELL) -> <> (robot_pos[2] == pending_next[2]))
}
