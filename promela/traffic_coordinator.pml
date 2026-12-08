/* ===========================================
* traffic_coordination.pml - Centralized-Assisted Traffic Coordinator
* Owner: Dung (feature/traffic_coordination)
* ============================================ */

proctype TrafficCoordinator() {
    byte i, j;
    byte target_cell;
    bool conflict_detected;

end_tc:
    do
    :: (turn_phase == PHASE_FALLBACK) ->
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

                // Check if any robot blocks or has higher priority for target_cell
                for (j : 0 .. NUM_ROBOTS - 1) {
                    if 
                    :: (i != j) ->
                        // 1. j is staying at target_cell and not leaving
                        if
                        :: (robot_pos[j] == target_cell &&
                            (robot_next[j] == target_cell || robot_next[j] == NO_CELL)) ->
                            conflict_detected = true;
                        :: else ->
                            skip;
                        fi;

                        // 2. Direct position swap (P01)
                        if
                        :: (robot_pos[j] == target_cell &&
                            (pending_next[j] == robot_pos[i] || robot_next[j] == robot_pos[i])) ->
                            conflict_detected = true;
                        :: else ->
                            skip;
                        fi;

                        // 3. j already granted target_cell, or j requests target_cell with higher A05 priority
                        if
                        :: (robot_next[j] == target_cell) ->
                            conflict_detected = true;
                        :: (pending_next[j] == target_cell && HAS_HIGHER_PRIORITY(j, i)) ->
                            conflict_detected = true;
                        :: else ->
                            skip;
                        fi;
                    :: else ->
                        skip;
                    fi;
                }

                // If there are no conflicts, TC grants the move for robot i 
                if
                :: (!conflict_detected) ->
                    // Check narrow aisle rule
                    if 
                    :: (cell_type[target_cell] == NARROW_AISLE && (aisle_count == 0 || aisle_direction == DIR_NONE)) ->
                        robot_next[i] = target_cell;
                    :: (cell_type[target_cell] != NARROW_AISLE) ->
                        robot_next[i] = target_cell;
                    :: else -> 
                        skip;
                    fi;
                :: else ->
                    skip;
                fi;
            :: else ->
                skip;
            fi;
        }

        // 3. Finalize Arbitration, switch to PHASE_COMMIT for robot to update
        turn_phase = PHASE_COMMIT;
    od;
}