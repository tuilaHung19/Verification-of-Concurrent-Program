/* ===========================================
* protocol.pml - Communication Interfaces, P2P Rules & Coordination Helpers
* Owner: Dung (feature/traffic_coordination)
* ============================================ */

/*
* Priority Rule A05:
* Assess priority between robot r1 and r2 when they face shared cells:
* 1. Robot having higher wait_count will win 
* 2. If equal, robot having lower rem_dist will win 
* 3. If equal again, robot having lower ID will win 
*
* Return true if r1 have lower priority than r2
*/
#define HAS_HIGHER_PRIORITY(r1,r2) ( \
    (wait_count[r1] > wait_count[r2]) || \
    (wait_count[r1] == wait_count[r2] && rem_dist[r1] < rem_dist[r2]) || \
    (wait_count[r1] == wait_count[r2] && rem_dist[r1] == rem_dist[r2] && r1 < r2) \    
)

/*
* Macro checks whether robot were actively moving:
* --> Only robots including MOVE_TO_SHELF, MOVE_TO_STATION and RETURNING_TO_START are counted as negotiable and stuckable
*/
#define IS_ACTIVE_MOVING(i) ( \
    (robot_state[i] == MOVE_TO_SHELF || \
    robot_state[i] == MOVE_TO_STATION || \
    robot_state[i] == RETURNING_TO_START) && \
    (pending_next[i] != NO_CELL) \
)