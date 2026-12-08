/* ===========================================
 * protocol.pml - Communication Interfaces, P2P Rules & Coordination Helpers
 * Owner: Dung (feature/coordination)
 * ============================================ */

/*
 * Priority Rule A05:
 * 1. Higher wait_count wins
 * 2. Lower rem_dist wins
 * 3. Lower robot ID wins
 */
#define HAS_HIGHER_PRIORITY(r1, r2) ( \
    (wait_count[r1] > wait_count[r2]) || \
    (wait_count[r1] == wait_count[r2] && rem_dist[r1] < rem_dist[r2]) || \
    (wait_count[r1] == wait_count[r2] && rem_dist[r1] == rem_dist[r2] && r1 < r2) \
)

/*
 * Macro checks whether robot is actively moving:
 */
#define IS_ACTIVE_MOVING(i) ( \
    (robot_state[i] == MOVE_TO_SHELF || \
     robot_state[i] == MOVE_TO_STATION || \
     robot_state[i] == RETURNING_TO_START) && \
    (pending_next[i] != NO_CELL) \
)
