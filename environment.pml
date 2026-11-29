/* environment.pml  -- Owner: Vinh
 * Warehouse GRID 6 x 3 (18 cells), cell id = row*GRID_W + col.
 *
 *          c0   c1   c2   c3   c4   c5
 *   r0:     0    1    #2   #3   P1   T       ids  0  1  2  3  4  5
 *   r1:     6    7    A8   A9   10   11            6  7  8  9 10 11
 *   r2:    12   13   #14  #15   P2   17            12 13 14 15 16 17
 *
 *   Start cells (parking)  : 0, 6, 12
 *   Lane / junction J1     : 1, 7, 13   (7 = aisle entrance, west side)
 *   Narrow aisle           : 8, 9       (shelves above and below, 1 cell wide)
 *   Junction J2            : 10         (aisle exit, east side)
 *   Pick cells             : 4 (P1), 16 (P2)
 *   Picking Station        : 5 (T)
 *   Shelves (obstacles)    : 2, 3, 14, 15
 *
 * AISLE_FORWARD  = travelling east  (7 -> 8 -> 9 -> 10)
 * AISLE_BACKWARD = travelling west  (10 -> 9 -> 8 -> 7)
 * Adjacency = 4-neighbours on the grid (up, down, right, left).
 */
#ifndef ENVIRONMENT_PML
#define ENVIRONMENT_PML

/* these three belong to common.pml in the final model */
#ifndef NUM_ROBOTS
#define NUM_ROBOTS 3
#endif
#ifndef NO_ROBOT
#define NO_ROBOT 255
#endif
#ifndef NO_CELL
#define NO_CELL 255
#endif

#define GRID_W    6
#define GRID_H    3
#define NUM_CELLS 18            /* GRID_W * GRID_H */

/* cell types */
#define C_OBSTACLE 0
#define C_FLOOR    1
#define C_START    2
#define C_AISLE    3
#define C_PICK     4
#define C_STATION  5

/* named cells */
#define CELL_J1      7          /* west entrance of the aisle */
#define CELL_J2      10         /* east exit of the aisle     */
#define CELL_STATION 5

mtype = { AISLE_FREE, AISLE_FORWARD, AISLE_BACKWARD };

/* ---- state owned by the environment ---- */
byte  cell_type[NUM_CELLS];
byte  cell_owner[NUM_CELLS];    /* robot id or NO_ROBOT */
mtype aisle_dir   = AISLE_FREE; /* direction currently allowed in the aisle */
byte  aisle_count = 0;          /* robots currently inside the aisle */
mtype robot_dir[NUM_ROBOTS];    /* direction of each robot inside the aisle, else AISLE_FREE */

/* ---- grid geometry (pure expressions) ----
 * NEXT(c,d): neighbour of cell c in direction d (0=N, 1=S, 2=E, 3=W), NO_CELL if off the grid */
#define NEXT(c,d) (((d)==0) -> (((c) >= GRID_W) -> ((c)-GRID_W) : NO_CELL) : \
                  (((d)==1) -> (((c) < NUM_CELLS-GRID_W) -> ((c)+GRID_W) : NO_CELL) : \
                  (((d)==2) -> ((((c)%GRID_W) < GRID_W-1) -> ((c)+1) : NO_CELL) : \
                               ((((c)%GRID_W) > 0) -> ((c)-1) : NO_CELL))))
#define ADJ(a,b) (NEXT(a,0)==(b) || NEXT(a,1)==(b) || NEXT(a,2)==(b) || NEXT(a,3)==(b))

#define WALKABLE(c)  (cell_type[c] != C_OBSTACLE)
#define IN_AISLE(c)  (cell_type[c] == C_AISLE)
#define ENTRY_DIR(from) (((from) == CELL_J1) -> AISLE_FORWARD : AISLE_BACKWARD)

/* entering the aisle is only allowed if it is empty or already used in the same direction */
#define AISLE_OK(from,to) (!(IN_AISLE(to) && !IN_AISLE(from)) || aisle_dir == AISLE_FREE || aisle_dir == ENTRY_DIR(from))

/* guard a robot (or the coordination layer) can use before moving */
#define MOVE_ALLOWED(from,to) (WALKABLE(to) && ADJ(from,to) && cell_owner[to] == NO_ROBOT && AISLE_OK(from,to))

/* ---- map construction (k = a local byte of the caller) ---- */
inline init_environment(k) {
  for (k : 0 .. NUM_CELLS-1)  { cell_owner[k] = NO_ROBOT; cell_type[k] = C_FLOOR }
  for (k : 0 .. NUM_ROBOTS-1) { robot_dir[k] = AISLE_FREE }
  cell_type[0] = C_START;  cell_type[6] = C_START;  cell_type[12] = C_START;
  cell_type[8] = C_AISLE;  cell_type[9] = C_AISLE;
  cell_type[4] = C_PICK;   cell_type[16] = C_PICK;
  cell_type[5] = C_STATION;
  cell_type[2] = C_OBSTACLE;  cell_type[3] = C_OBSTACLE;
  cell_type[14] = C_OBSTACLE; cell_type[15] = C_OBSTACLE
}

/* sanity check of the map: adjacency is symmetric (a, b = local bytes of the caller) */
inline check_map(a, b) {
  for (a : 0 .. NUM_CELLS-1) {
    for (b : 0 .. NUM_CELLS-1) {
      assert(ADJ(a,b) == ADJ(b,a))
    }
  }
}

/* ---- one robot step; the caller updates its own robot_pos afterwards ---- */
inline env_move(r, from, to) {
  atomic {
    assert(WALKABLE(to));                                  /* P03: never enter a shelf */
    assert(ADJ(from, to));
    assert(cell_owner[from] == r);
    assert(cell_owner[to] == NO_ROBOT);                    /* P03: one robot per cell  */
    cell_owner[from] = NO_ROBOT;
    cell_owner[to]   = r;
    if
    :: IN_AISLE(to) && !IN_AISLE(from) ->                  /* entering the aisle */
         assert(aisle_dir == AISLE_FREE || aisle_dir == ENTRY_DIR(from));   /* P03: no opposing use */
         aisle_dir = ENTRY_DIR(from);
         robot_dir[r] = ENTRY_DIR(from);
         aisle_count++
    :: IN_AISLE(from) && !IN_AISLE(to) ->                  /* leaving the aisle */
         robot_dir[r] = AISLE_FREE;
         aisle_count--;
         if
         :: aisle_count == 0 -> aisle_dir = AISLE_FREE
         :: else -> skip
         fi
    :: else -> skip
    fi
  }
}

#endif
