/* environment.pml
 * Small warehouse map + cell occupancy + narrow-aisle bookkeeping.
 *
 * MAP (cell ids):
 *   0,1,2 = ROBOT START (parking, each adjacent to 3)
 *   3     = junction J1 (start side of the aisle)
 *   4,5   = NARROW AISLE (single-file, 4 is next to J1, 5 is next to J2)
 *   6     = junction J2 (warehouse side of the aisle)
 *   7,8   = PICK cells (shelf access)
 *   9     = PICKING STATION (capacity 1 = one cell)
 *   10,11 = SHELVES (obstacles, no neighbours)
 *
 *   [0][1][2]--[3]--[4]==[5]--[6]--[7]
 *                              |---[8]
 *                              |---[9] station
 *
 * AISLE_FORWARD  = travelling 3 -> 4 -> 5 -> 6
 * AISLE_BACKWARD = travelling 6 -> 5 -> 4 -> 3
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

#define NUM_CELLS 12
#define MAX_NEIGH 4
#define ADJ_SIZE  48            /* NUM_CELLS * MAX_NEIGH */

/* cell types */
#define C_OBSTACLE 0
#define C_FLOOR    1
#define C_START    2
#define C_AISLE    3
#define C_PICK     4
#define C_STATION  5

/* named cells */
#define CELL_J1      3
#define CELL_J2      6
#define CELL_STATION 9

mtype = { AISLE_FREE, AISLE_FORWARD, AISLE_BACKWARD };

/* ---- state owned by the environment ---- */
byte  cell_type[NUM_CELLS];
byte  adj[ADJ_SIZE];            /* neighbours of c: adj[c*MAX_NEIGH .. +3], NO_CELL = unused */
byte  deg[NUM_CELLS];
byte  cell_owner[NUM_CELLS];    /* robot id or NO_ROBOT */
mtype aisle_dir   = AISLE_FREE; /* direction currently allowed in the aisle */
byte  aisle_count = 0;          /* robots currently inside the aisle */
mtype robot_dir[NUM_ROBOTS];    /* direction of each robot inside the aisle, else AISLE_FREE */

/* ---- queries (pure expressions) ---- */
#define ADJ(a,b) (adj[(a)*MAX_NEIGH]==(b) || adj[(a)*MAX_NEIGH+1]==(b) || adj[(a)*MAX_NEIGH+2]==(b) || adj[(a)*MAX_NEIGH+3]==(b))
#define WALKABLE(c)  (cell_type[c] != C_OBSTACLE)
#define IN_AISLE(c)  (cell_type[c] == C_AISLE)
#define ENTRY_DIR(from) (((from) == CELL_J1) -> AISLE_FORWARD : AISLE_BACKWARD)

/* entering the aisle is only allowed if it is empty or already used in the same direction */
#define AISLE_OK(from,to) (!(IN_AISLE(to) && !IN_AISLE(from)) || aisle_dir == AISLE_FREE || aisle_dir == ENTRY_DIR(from))

/* guard a robot (or the coordination layer) can use before moving */
#define MOVE_ALLOWED(from,to) (WALKABLE(to) && ADJ(from,to) && cell_owner[to] == NO_ROBOT && AISLE_OK(from,to))

/* ---- map construction ---- */
inline add_edge(a, b) {
  adj[(a)*MAX_NEIGH + deg[a]] = b; deg[a]++;
  adj[(b)*MAX_NEIGH + deg[b]] = a; deg[b]++
}

/* k = a local byte of the caller */
inline init_environment(k) {
  for (k : 0 .. ADJ_SIZE-1)   { adj[k] = NO_CELL }
  for (k : 0 .. NUM_CELLS-1)  { cell_owner[k] = NO_ROBOT; cell_type[k] = C_FLOOR; deg[k] = 0 }
  for (k : 0 .. NUM_ROBOTS-1) { robot_dir[k] = AISLE_FREE }
  cell_type[0] = C_START;  cell_type[1] = C_START;  cell_type[2] = C_START;
  cell_type[4] = C_AISLE;  cell_type[5] = C_AISLE;
  cell_type[7] = C_PICK;   cell_type[8] = C_PICK;
  cell_type[9] = C_STATION;
  cell_type[10] = C_OBSTACLE; cell_type[11] = C_OBSTACLE;
  add_edge(0,3); add_edge(1,3); add_edge(2,3); add_edge(3,4);
  add_edge(4,5); add_edge(5,6);
  add_edge(6,7); add_edge(6,8); add_edge(6,9)
}

/* sanity checks of the map itself (a, b = local bytes of the caller) */
inline check_map(a, b) {
  for (a : 0 .. NUM_CELLS-1) {
    for (b : 0 .. NUM_CELLS-1) {
      assert(ADJ(a,b) == ADJ(b,a));                        /* two-way cells */
      assert(!ADJ(a,b) || (WALKABLE(a) && WALKABLE(b)))    /* no edge touches a shelf */
    }
  }
}

/* ---- one robot step; the caller updates its own robot_pos afterwards ---- */
inline env_move(r, from, to) {
  atomic {
    assert(WALKABLE(to));
    assert(ADJ(from, to));
    assert(cell_owner[from] == r);
    assert(cell_owner[to] == NO_ROBOT);                    /* P03: one robot per cell */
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
