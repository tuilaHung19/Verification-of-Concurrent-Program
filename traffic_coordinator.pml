#ifndef TRAFFIC_COORDINATOR_PML
#define TRAFFIC_COORDINATOR_PML

/* ================================================================
 * TRAFFIC COORDINATOR
 * - MONITOR: compare each committed position with the previous turn.
 *   TC owns last_pos[] and wait_count[]; stationary active Robots age.
 * - FALLBACK: re-arbitrate stalled forward requests and grant the shared
 *   transit-network reservation to one eligible entrant using A05.
 * - The TC is the only writer that acquires transit_owner; Environment releases it.
 * - It never re-plans, reverses, or backtracks a Robot.
 * ================================================================ */

proctype TrafficCoordinator()
{
    byte i;
    byte j;   /* used by the shared P2P arbitration inline */
    byte candidate;
    bool allowed;

    do
    /* Observe every complete turn before opening the next REPORT phase. */
    :: (turn_phase == PHASE_MONITOR) ->
        for (i : 0 .. NUM_ROBOTS-1) {
            if
            :: IS_TRAVELLING(i) ->
                if
                :: (robot_pos[i] == last_pos[i]) ->
                    if
                    :: (wait_count[i] < MAX_WAIT) -> wait_count[i]++
                    :: else -> skip
                    fi
                :: else ->
                    wait_count[i] = 0;
                    stall_triggered[i] = false
                fi
            :: else ->
                wait_count[i] = 0;
                stall_triggered[i] = false
            fi;
            last_pos[i] = robot_pos[i]
        };
        atomic {
            (turn_phase == PHASE_MONITOR);
            turn_phase = PHASE_REPORT
        }

    /* All Robots are waiting at the COMMIT guard while TC arbitrates. */
    :: (turn_phase == PHASE_FALLBACK) ->
        assert(HAS_ANY_STALL || HAS_TRANSIT_ENTRY_REQUEST);

        /* Acquire the shared transit token before any Robot enters the
         * protected network. Choose the highest A05 priority request. */
        if
        :: (transit_owner == NO_ROBOT) ->
            candidate = NO_ROBOT;
            for (i : 0 .. NUM_ROBOTS-1) {
                if
                :: (IS_ACTIVE_MOVING(i) &&
                    !IN_TRANSIT_ZONE(robot_pos[i]) &&
                    IN_TRANSIT_ZONE(pending_next[i])) ->
                    if
                    :: (candidate == NO_ROBOT) -> candidate = i
                    :: else ->
                        if
                        :: HAS_HIGHER_PRIORITY(i,candidate) -> candidate = i
                        :: else -> skip
                        fi
                    fi
                :: else -> skip
                fi
            };

            if
            :: (candidate != NO_ROBOT) ->
                assert(!IN_TRANSIT_ZONE(robot_pos[0]));
                assert(!IN_TRANSIT_ZONE(robot_pos[1]));
                assert(!IN_TRANSIT_ZONE(robot_pos[2]));
                transit_owner = candidate;
                p2p_can_move(candidate,robot_pos[candidate],pending_next[candidate],allowed);
                if
                :: allowed -> robot_next[candidate] = pending_next[candidate]
                :: else ->
                    robot_next[candidate] = robot_pos[candidate];
                    transit_owner = NO_ROBOT
                fi
            :: else -> skip
            fi
        :: else -> skip
        fi;

        for (i : 0 .. NUM_ROBOTS-1) {
            if
            :: (IS_ACTIVE_MOVING(i) && wait_count[i] >= STALL_THRESHOLD) ->
                stall_triggered[i] = true;
                p2p_can_move(i,robot_pos[i],pending_next[i],allowed);
                if
                :: allowed -> robot_next[i] = pending_next[i]
                :: else -> robot_next[i] = robot_pos[i]
                fi
            :: else -> skip
            fi
        };

        atomic {
            (turn_phase == PHASE_FALLBACK);
            turn_phase = PHASE_COMMIT
        }
    od
}

#endif
