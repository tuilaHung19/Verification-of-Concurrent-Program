/*
 * Standalone Traffic Coordinator test using Vinh's real 6x3 map.
 * Two robots request the same junction cell (7). Robot 1 has higher wait_count,
 * so A05 should grant Robot 1 first. Robot 0 should be admitted after the cell clears.
 */
#include "../common.pml"
#include "../environment.pml"
#include "../movement_protocol.pml"
#include "../traffic_coordinator.pml"
#include "../properties/environment_properties.pml"
#include "../properties/coordination_properties.pml"

inline test_step(r, destination)
{
    pending_next[r] = destination;
    robot_next[r] = destination;
    env_move(r, robot_pos[r], destination);
    pending_next[r] = NO_CELL
}

init
{
    byte k;
    byte a;
    byte b;
    byte i;

    atomic {
        init_environment(k);
        check_map(a,b);

        /* Initialize all per-robot fields, including no pending requests. */
        for (i : 0 .. NUM_ROBOTS-1) {
            robot_state[i] = IDLE;
            robot_pos[i] = NO_CELL;
            robot_next[i] = NO_CELL;
            pending_next[i] = NO_CELL;
            wait_count[i] = 0;
            rem_dist[i] = 0;
            stall_triggered[i] = false
        }

        robot_pos[0] = 1;
        robot_pos[1] = 6;
        robot_pos[2] = 12;
        cell_owner[1] = 0;
        cell_owner[6] = 1;
        cell_owner[12] = 2;

        robot_state[0] = MOVE_TO_SHELF;
        robot_state[1] = MOVE_TO_SHELF;
        robot_state[2] = IDLE;

        robot_next[0] = 1;
        robot_next[1] = 6;
        robot_next[2] = 12;
        pending_next[0] = 7;
        pending_next[1] = 7;
        pending_next[2] = NO_CELL;

        wait_count[0] = STALL_THRESHOLD;
        wait_count[1] = STALL_THRESHOLD + 1;
        wait_count[2] = 0;
        rem_dist[0] = 4;
        rem_dist[1] = 4;
        rem_dist[2] = 0;

        run TrafficCoordinator()
    }

    /* Round 1: Robot 1 has higher waiting time and should win cell 7. */
    /* Demo/test driver represents the completed REPORT and NEGOTIATE phases. */
    turn_phase = PHASE_REPORT;
    turn_phase = PHASE_NEGOTIATE;
    turn_phase = PHASE_FALLBACK;
    (turn_phase == PHASE_COMMIT);
    assert(P04_STALL_DETECTED_ALL);
    assert(P04_NO_FALSE_STALL_ALL);
    assert(robot_next[1] == 7);
    assert(robot_next[0] == robot_pos[0]);

    env_move(1, 6, 7);
    pending_next[1] = NO_CELL;
    wait_count[1] = 0;
    turn_phase = PHASE_REPORT;

    /* Robot 1 passes through the aisle and exits; this frees cell 7. */
    test_step(1, 8);
    test_step(1, 9);
    test_step(1, 10);
    test_step(1, 11);
    robot_state[1] = RETURNING_TO_START;
    test_step(1, 10);
    test_step(1, 9);
    test_step(1, 8);
    test_step(1, 7);
    test_step(1, 6);
    robot_state[1] = IDLE;

    /* Round 2: Robot 0 is still stalled; cell 7 is now free. */
    robot_next[0] = robot_pos[0];
    pending_next[0] = 7;
    wait_count[0] = STALL_THRESHOLD;
    robot_next[1] = robot_pos[1];
    pending_next[1] = NO_CELL;

    /* Demo/test driver represents the completed REPORT and NEGOTIATE phases. */
    turn_phase = PHASE_REPORT;
    turn_phase = PHASE_NEGOTIATE;
    turn_phase = PHASE_FALLBACK;
    (turn_phase == PHASE_COMMIT);
    assert(P04_STALL_DETECTED_ALL);
    assert(P04_NO_FALSE_STALL_ALL);
    assert(robot_next[0] == 7);

    env_move(0, 1, 7);
    pending_next[0] = NO_CELL;
    wait_count[0] = 0;
    turn_phase = PHASE_REPORT;

    /* Verify that same-direction aisle use is allowed after the aisle is free. */
    test_step(0, 8);
    test_step(0, 9);
    test_step(0, 10);

    assert(aisle_count == 0);
    assert(aisle_dir == AISLE_FREE);
    assert(robot_pos[0] != robot_pos[1]);
    assert(robot_pos[1] == 6)
}
