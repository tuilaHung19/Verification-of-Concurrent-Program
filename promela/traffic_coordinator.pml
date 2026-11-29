/* ===========================================
* traffic_coordination.pml - Centralized-Assisted Traffic Coordinator
* Owner: Dung (feature/traffic_coordination)
* ============================================ */

proctype TrafficCoordinator() {
    byte i, j;
    byte target_cell;
    bool conflict_detected;

    do
    :: atomic {
        // Wait till PHASE_FALLBACK
        (turn_phase == PHASE_FALLBACK) ->

        // 1. Check and trigger stall_triggered toward the stuck robot >= K turn
        for (i:0 .. NUM_ROBOTS - 1) {
            if
            :: IS_ACTIVE_MOVING(i) && (wait_count[i] >= STALL_THRESHOLD) ->
                stall_triggered[i] = true;
            :: else ->
                stall_triggered[i] = false;
            fi;
        }

        // 2. Arbitrate Prolonged Stall following Rules A05
        for (i : 0 .. NUM_ROBOTS - 1) {
            if 
            :: stall_triggered[i] && (robot_next[i] == robot_pos[i]) ->
                target_cell = pending_next[i];
                conflict_detected = false;

                // Check if any robot want to access target_cell
                for (j : 0 .. NUM_ROBOTS - 1) {
                    if 
                    :: (i != j) ->
                        if
                        // 1st case: j want to access target_cell too
                        :: (robot_next[j] == target_cell || pending_next[j] == target_cell) ->
                            if
                            :: HAS_HIGHER_PRIORITY(j, i) ->
                                conflict_detected = true;
                            :: else ->
                                // i has higher priority than j
                                skip;
                            fi;
                        
                        // 2nd case: j is staying at target_cell for a while and not move yet
                        :: (robot_pos[j] == target_cell && robot_next[j] == target_cell) ->
                            conflict_detected = true;
                        :: else ->
                            skip;
                        fi;
                    :: else ->
                        skip;
                    fi;
                }

                // If there are no robot having higher priority, TC will grant the move for robot i 
                if
                :: (!conflict_detected) ->
                    // Check one-file characteristic of the narrow aisle 
                    if 
                    :: (cell_type[target_cell] == NARROW_AISLE && aisle_count > 0) ->
                        // Move with the same direction with the existed thread
                        robot_next[i] = target_cell;
                    :: (cell_type[target_cell] != NARROW_AISLE) ->
                        robot_next[i] = target_cell;
                    :: else -> 
                        skip;
                    fi;
                :: else ->
                    skip;
                fi;
            :: else;
                skip;
            fi;
        }

        // 3. Finalize Arbitration, switch to PHASE_COMMIT for robot to update
        turn_phase = PHASE_COMMIT;
    }
    od;
}