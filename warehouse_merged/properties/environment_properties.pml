/*
 * Environment / P03 properties.
 * The current formulas explicitly cover 3 robots (NUM_ROBOTS == 3).
 */

// collision avoidance: each robot's position is pairwise distinct
#define NO_SHARED_CELL (robot_pos[0] != robot_pos[1] && robot_pos[0] != robot_pos[2] && robot_pos[1] != robot_pos[2])
// cannot stay in obstacle/wall
#define NO_OBSTACLE (cell_type[robot_pos[0]] != C_OBSTACLE && cell_type[robot_pos[1]] != C_OBSTACLE && cell_type[robot_pos[2]] != C_OBSTACLE)

#define OWNER_OK (cell_owner[robot_pos[0]] == 0 && cell_owner[robot_pos[1]] == 1 && cell_owner[robot_pos[2]] == 2)
// station must not be occupied by more than 1 robot at a time
#define STATION_CAP1 (((robot_pos[0] == CELL_STATION) + (robot_pos[1] == CELL_STATION) + (robot_pos[2] == CELL_STATION)) <= 1)
// examining direction of an aisle
#define IN_DIR(d) (robot_dir[0] == (d) || robot_dir[1] == (d) || robot_dir[2] == (d))
// no opposite direction in an aisle
#define NO_OPPOSING (!(IN_DIR(AISLE_FORWARD) && IN_DIR(AISLE_BACKWARD)))

ltl p03_cell { [] NO_SHARED_CELL }
ltl p03_obstacle { [] NO_OBSTACLE }
ltl p03_owner { [] OWNER_OK }
ltl p03_station { [] STATION_CAP1 }
ltl p03_aisle { [] NO_OPPOSING }
