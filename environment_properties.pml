/* properties/environment_properties.pml 
 * Needs (declared before this file is included): robot_pos[], and environment.pml.
 * Written for NUM_ROBOTS == 3 (macros list the robots explicitly).
 */
#define NO_SHARED_CELL (robot_pos[0] != robot_pos[1] && robot_pos[0] != robot_pos[2] && robot_pos[1] != robot_pos[2])
#define NO_OBSTACLE    (cell_type[robot_pos[0]] != C_OBSTACLE && cell_type[robot_pos[1]] != C_OBSTACLE && cell_type[robot_pos[2]] != C_OBSTACLE)
#define OWNER_OK       (cell_owner[robot_pos[0]] == 0 && cell_owner[robot_pos[1]] == 1 && cell_owner[robot_pos[2]] == 2)
#define STATION_CAP1   (((robot_pos[0] == CELL_STATION) + (robot_pos[1] == CELL_STATION) + (robot_pos[2] == CELL_STATION)) <= 1)
#define IN_DIR(d)      (robot_dir[0] == (d) || robot_dir[1] == (d) || robot_dir[2] == (d))
#define NO_OPPOSING    (!(IN_DIR(AISLE_FORWARD) && IN_DIR(AISLE_BACKWARD)))

ltl p03_cell     { [] NO_SHARED_CELL }   /* at most one robot per cell            */
ltl p03_obstacle { [] NO_OBSTACLE }      /* nobody stands on a shelf              */
ltl p03_owner    { [] OWNER_OK }         /* cell_owner agrees with robot_pos      */
ltl p03_station  { [] STATION_CAP1 }     /* Picking Station capacity 1            */
ltl p03_aisle    { [] NO_OPPOSING }      /* never FORWARD and BACKWARD together   */
