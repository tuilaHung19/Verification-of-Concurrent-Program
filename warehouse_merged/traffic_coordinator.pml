/*
 * traffic_coordinator.pml
 * Dung's centralized-assisted fallback arbiter.
 * The caller/robot side prepares robot_next and pending_next, then switches
 * turn_phase to PHASE_FALLBACK. TC resolves prolonged stalls and switches to
 * PHASE_COMMIT. The caller commits approved moves through env_move().
 */

proctype TrafficCoordinator()
{
    byte i;
    byte j;
    byte target_cell;
    bool conflict_detected;

end_tc:
    do
    :: atomic {
        // FALLBACK = robots cannot resolve their conflicts 
        (turn_phase == PHASE_FALLBACK) ->

        /* 1. Detect robots that have been blocked for K turns. */
        for (i : 0 .. NUM_ROBOTS-1) {
            if
            :: IS_ACTIVE_MOVING(i) && (wait_count[i] >= STALL_THRESHOLD) ->
                stall_triggered[i] = true
            :: else ->
                stall_triggered[i] = false
            fi
        }

        /* 2. Resolve each prolonged stall using A05 priority. */
        for (i : 0 .. NUM_ROBOTS-1) {
            if
            :: stall_triggered[i] && (robot_next[i] == robot_pos[i]) ->
                target_cell = pending_next[i];
                conflict_detected = false;

                // scan other robots
                for (j : 0 .. NUM_ROBOTS-1) {
                    if
                    :: (i != j) ->
                        if
                        /* Another robot also requests the same target. */
                        :: (robot_next[j] == target_cell || pending_next[j] == target_cell) ->
                            if
                            :: HAS_HIGHER_PRIORITY(j, i) -> conflict_detected = true
                            :: else -> skip
                            fi

                        /* Another robot occupies the target and is not leaving. */
                        :: (robot_pos[j] == target_cell && robot_next[j] == robot_pos[j]) ->
                            conflict_detected = true
                        :: else -> skip
                        fi
                    :: else -> skip
                    fi
                }

                /* 3. Grant only if no higher-priority conflict and map rules allow it. */
                if
                :: (!conflict_detected &&
                    WALKABLE(target_cell) &&
                    ADJ(robot_pos[i], target_cell) &&
                    AISLE_OK(robot_pos[i], target_cell)) ->
                    robot_next[i] = target_cell
                :: else -> skip
                fi

            :: else -> skip
            fi
        }

        /* Robot/test driver commits the approved moves after this phase. */
        turn_phase = PHASE_COMMIT
    }
    od
}
