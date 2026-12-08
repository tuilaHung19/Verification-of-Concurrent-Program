/* ===========================================
* coordination_test.pml - Standalone Test Harness for TrafficCoordinator 
* Owner: Dung (feature/traffic_coordination)
* Verifies: P04 (Prolonged Stall Arbitration) & P06 (Starvation Freedom)
* ============================================ */

#include "../common.pml"
#include "../protocol.pml"
#include "../traffic_coordinator.pml"
#include "../properties/coordination_properties.pml"

/* Minimap for testing:
* Cell 0 (Start) <---> Cell 1 (Aisle) <---> Cell 2 (Finish)
*/

inline init_test_map() {
    cell_type[0] = START;
    cell_type[1] = WALKABLE;
    cell_type[2] = STATION;

    cell_owner[0] = 0;
    cell_owner[1] = 1;
    cell_owner[2] = NO_ROBOT;

    ADJ(0,1) = true; ADJ(1,0) = true;
    ADJ(1,2) = true; ADJ(2,1) = true;
}

// Process create time unit and simulation robot controller
proctype TestDriver() {
    byte turn = 0;

    // Loop to simulate 7 turns:
    // Turns 0..3: Cell 1 is occupied by Robot 1 (Robot 0 stalls >= STALL_THRESHOLD at Turn 3 while Cell 1 is still occupied)
    // Turn 4+: Robot 1 moves to Cell 2, TC grants Cell 1 to stalled Robot 0
    do 
    :: (turn < 7) ->
        // 1. Report phase 
        (turn_phase == PHASE_REPORT) ->
        if
        :: (robot_pos[0] == pending_next[0]) -> pending_next[0] = NO_CELL;
        :: else -> skip;
        fi;
        if
        :: (robot_pos[1] == pending_next[1]) -> pending_next[1] = NO_CELL;
        :: else -> skip;
        fi;
        turn_phase = PHASE_NEGOTIATE;

        // 2. Negotiate phase 
        (turn_phase == PHASE_NEGOTIATE) ->
        if
        :: (turn < 4) ->
            // In first 4 turns, Cell 1 is occupied by Robot 1, Robot 0 needs to wait 
            robot_next[0] = robot_pos[0];
            robot_next[1] = robot_pos[1];
        :: else ->
            // After 4 turns, Robot 1 will leave the cell 1 and move to cell 2
            pending_next[1] = 2;
            robot_next[1] = 2;
            robot_next[0] = robot_pos[0];
        fi;
        turn_phase = PHASE_FALLBACK;

        // 3. Fallback phase 
        // TrafficCoordinator will automatically wake up at this phase to check and arbitrate 
        (turn_phase == PHASE_COMMIT);

        // 4. Commit phase 
        // Check safety properties P04 at this phase
        assert(p04_stall_detected_all);
        assert(p04_no_false_stall_all);

        // Update the position for Robot 0
        if 
        :: (robot_next[0] != robot_pos[0]) ->
            cell_owner[robot_pos[0]] = NO_ROBOT;
            robot_pos[0] = robot_next[0];
            cell_owner[robot_pos[0]] = 0;
            wait_count[0] = 0;
        :: else ->
            wait_count[0] = wait_count[0] + 1;
        fi;

        // Update the position for Robot 1
        if
        :: (robot_next[1] != robot_pos[1]) ->
            cell_owner[robot_pos[1]] = NO_ROBOT;
            robot_pos[1] = robot_next[1];
            cell_owner[robot_pos[1]] = 1;
            wait_count[1] = 0;
        :: else ->
            skip;
        fi;

        turn = turn + 1;
        turn_phase = PHASE_REPORT;
    :: else ->
        break;
    od;

    assert(robot_pos[0] == 1 && robot_pos[1] == 2);
}

// Initialize state and launch concurrent processes
init {
    atomic {
        init_test_map();

        // Robot 0: Moving to find shelf, stay at cell 0, want to get to cell 1
        robot_state[0] = MOVE_TO_SHELF;
        robot_pos[0] = 0;
        robot_next[0] = 0;
        pending_next[0] = 1;
        wait_count[0] = 0;
        rem_dist[0] = 2;

        // Robot 1: Initial cell at 1
        robot_state[1] = MOVE_TO_SHELF;
        robot_pos[1] = 1;
        robot_next[1] = 1;
        pending_next[1] = 1;
        wait_count[1] = 0;
        rem_dist[1] = 1;

        // Robot 2: Initial as IDLE
        robot_state[2] = IDLE;
        robot_pos[2] = 0;
        robot_next[2] = 0;
        pending_next[2] = NO_CELL;
        wait_count[2] = 0;

        turn_phase = PHASE_REPORT;

        run TrafficCoordinator();
        run TestDriver();
    }
}