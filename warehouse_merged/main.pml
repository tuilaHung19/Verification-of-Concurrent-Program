#include "common.pml"
#include "environment.pml"
#include "movement_protocol.pml"
#include "task_protocol.pml"
#include "task_manager.pml"
#include "traffic_coordinator.pml"
#include "robot.pml"

init {
    byte k, r;
    atomic {
        init_environment(k);
        check_map(k, r);

        /* Initialize tasks */
        task_status[TASK_01] = AVAILABLE;
        task_owner[TASK_01] = NO_ROBOT;
        task_shelf_cell[TASK_01] = 5;   /* P1 */

        task_status[TASK_02] = AVAILABLE;
        task_owner[TASK_02] = NO_ROBOT;
        task_shelf_cell[TASK_02] = 29;  /* P2 */

        /* Place robots at C_START cells: 0, 6, 12 */
        for (r : 0 .. NUM_ROBOTS-1) {
            robot_state[r] = IDLE;
            robot_pos[r] = r * GRID_W;
            robot_next[r] = robot_pos[r];
            pending_next[r] = NO_CELL;
            wait_count[r] = 0;
            rem_dist[r] = 0;
            cell_owner[robot_pos[r]] = r
        }

        turn_phase = PHASE_REPORT;
        run TaskManager();
        run TrafficCoordinator();
        for (r : 0 .. NUM_ROBOTS-1) {
            run Robot(r)
        }
    }
}