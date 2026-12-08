/* ===========================================
* coordination_properties.pml - Formal Verification Properties for Coordination 
* Assigned Properties: P04 (Prolonged Stall Arbitration), P06 (Starvation freedom)
* Owner: Dung (feature/traffic_coordination)
* ============================================ */

/* 
* P04 - Prolonged Stall Arbitration (Safety Invariants):
* Check correctness of Traffic Coordinator (TC) at phase PHASE_FALLBACK
*/

// 1. An active robot got stuck >= STALL_THRESHOLD turns MUST be activated stall_triggered 
#define p04_stall_detected_all \
    ((!IS_ACTIVE_MOVING(0) || wait_count[0] < STALL_THRESHOLD || stall_triggered[0]) && \
     (!IS_ACTIVE_MOVING(1) || wait_count[1] < STALL_THRESHOLD || stall_triggered[1]) && \
     (!IS_ACTIVE_MOVING(2) || wait_count[2] < STALL_THRESHOLD || stall_triggered[2]))

// 2. Do not activate stall_triggered for robot at IDLE, PICKING and DELIVERING
#define p04_no_false_stall_all \
    ((robot_state[0] != IDLE && robot_state[0] != PICKING && robot_state[0] != DELIVERING) || !stall_triggered[0]) && \
    ((robot_state[1] != IDLE && robot_state[1] != PICKING && robot_state[1] != DELIVERING) || !stall_triggered[1]) && \
    ((robot_state[2] != IDLE && robot_state[2] != PICKING && robot_state[2] != DELIVERING) || !stall_triggered[2])


/*
* P06 - Starvation Freedom (Liveness - Linear Temporal Logic):
* If a robot has valid pending_next request, it will not be stuck forever:
 * at last, the proposal will be accepted (robot_next achieve that cell or the robot reach that cell)
 * In the integrated Robot model, pending_next is cleared atomically after a successful
 * move, so clearing the request is also an observable completion condition.
*/

ltl p06_starvation_free_r0 {
    [] ( (pending_next[0] != NO_CELL) -> <> ((robot_pos[0] == pending_next[0]) || (pending_next[0] == NO_CELL)) )
}

ltl p06_starvation_free_r1 {
    [] ( (pending_next[1] != NO_CELL) -> <> ((robot_pos[1] == pending_next[1]) || (pending_next[1] == NO_CELL)) )
}

ltl p06_starvation_free_r2 {
    [] ( (pending_next[2] != NO_CELL) -> <> ((robot_pos[2] == pending_next[2]) || (pending_next[2] == NO_CELL)) )
}
