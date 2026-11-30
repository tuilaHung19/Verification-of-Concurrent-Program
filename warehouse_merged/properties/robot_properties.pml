// no more than 1 robot in a cell
#define NO_SAME_CELL ( \
    (robot_pos[0] != robot_pos[1]) && \
    (robot_pos[0] != robot_pos[2]) && \
    (robot_pos[1] != robot_pos[2]) \
)

// no position swap
#define NO_HEAD_ON_SWAP ( \
    !(robot_pos[0] == robot_next[1] && robot_pos[1] == robot_next[0] && robot_pos[0] != robot_pos[1]) && \
    !(robot_pos[0] == robot_next[2] && robot_pos[2] == robot_next[0] && robot_pos[0] != robot_pos[2]) && \
    !(robot_pos[1] == robot_next[2] && robot_pos[2] == robot_next[1] && robot_pos[1] != robot_pos[2]) \
)

ltl p01_collision_avoidance {
    [] (NO_SAME_CELL && NO_HEAD_ON_SWAP)
}

//checking if a robot is resting at robot start
#define AT_START_IDLE(i) (robot_state[i] == IDLE && robot_pos[i] == home_cell[i])

// all robots return to robot start
ltl return_to_start_liveness {
    [] (
        ((robot_state[0] != IDLE) -> <> AT_START_IDLE(0)) &&
        ((robot_state[1] != IDLE) -> <> AT_START_IDLE(1)) &&
        ((robot_state[2] != IDLE) -> <> AT_START_IDLE(2))
    )
}