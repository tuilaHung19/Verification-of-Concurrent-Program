/*
 * movement_protocol.pml
 * Dung's movement-priority rules and active-movement predicate.
 * The current TC model communicates through shared movement snapshots
 * (robot_pos, robot_next, pending_next, wait_count, rem_dist) and turn_phase.
 * This file does not declare a movement channel.
 */

/* A05: larger wait_count, then shorter remaining distance, then lower Robot ID. */
// determining the priority for 2 robots, currently used in Traffic coordinator
// and robot local negotiation
#define HAS_HIGHER_PRIORITY(r1, r2) ( \
    (wait_count[r1] > wait_count[r2]) || \
    (wait_count[r1] == wait_count[r2] && rem_dist[r1] < rem_dist[r2]) || \
    (wait_count[r1] == wait_count[r2] && rem_dist[r1] == rem_dist[r2] && r1 < r2) \
)

// determine if a robot is in a moving state but not moving
#define IS_ACTIVE_MOVING(i) ( \
    (robot_state[i] == MOVE_TO_SHELF || \
     robot_state[i] == MOVE_TO_STATION || \
     robot_state[i] == RETURNING_TO_START) && \
    (pending_next[i] != NO_CELL) \
)
