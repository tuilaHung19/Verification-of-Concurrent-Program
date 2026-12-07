/* Integrated Warehouse Robot Coordination model. */
#include "common.pml"
#include "environment.pml"
#include "task_manager.pml"
#include "traffic_coordinator.pml"
#include "robot.pml"
#include "properties.pml"

init {
    byte r;

    atomic {
        init_environment(r);
        validate_environment();

        /* Publish two picking tasks. */
        task_status[TASK_01] = AVAILABLE;
        task_owner[TASK_01] = NO_ROBOT;
        assignment_count[TASK_01] = 0;
        completed_count[TASK_01] = 0;

        task_status[TASK_02] = AVAILABLE;
        task_owner[TASK_02] = NO_ROBOT;
        assignment_count[TASK_02] = 0;
        completed_count[TASK_02] = 0;

        /* Place three robots at the three Robot Start cells: 0, 8, 16. */
        for (r : 0 .. NUM_ROBOTS-1) {
            robot_state[r] = IDLE;
            robot_pos[r] = HOME_CELL(r);
            last_pos[r] = HOME_CELL(r);
            pending_next[r] = NO_CELL;
            robot_next[r] = HOME_CELL(r);
            wait_count[r] = 0;
            rem_dist[r] = 0;
            stall_triggered[r] = false;
            tm_reply[r] = REPLY_NONE
        }

        turn_phase = PHASE_REPORT;
        turn_ready_count = 0;
        transit_owner = NO_ROBOT;

        run TaskManager();
        run TrafficCoordinator();
        for (r : 0 .. NUM_ROBOTS-1) {
            run Robot(r)
        }

        /* Prevent LTL claims from inspecting default-zero globals before
         * all Robot positions, tasks, channels and snapshots are initialized. */
        system_ready = true
    }
}
