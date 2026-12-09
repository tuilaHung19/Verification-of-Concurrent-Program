#ifndef ENVIRONMENT_PML
#define ENVIRONMENT_PML

/* ================================================================
 * FIXED WAREHOUSE ENVIRONMENT — 8 x 4 = 32 cells
 *
 * Cell layout (row-major IDs):
 * r0:  0   1  #2  #3   4  P5  #6  #7
 * r1:  8   9  A10 A11 12  13  14  T15
 * r2: 16  17  #18 #19 20  21  22  23
 * r3: 24  25  #26 #27 28  P29 #30 #31
 *
 * Starts: 0, 8, 16 | Narrow aisle: 10, 11
 * Shelves/obstacles: 2,3,6,7,18,19,26,27,30,31
 * Picking cells: 5 and 29 | Picking Station: 15
 * ================================================================ */

#define IS_OBSTACLE(c) ( \
    ((c) == 2)  || ((c) == 3)  || ((c) == 6)  || ((c) == 7)  || \
    ((c) == 18) || ((c) == 19) || ((c) == 26) || ((c) == 27) || \
    ((c) == 30) || ((c) == 31) \
)

#define WALKABLE(c) (((c) < NUM_CELLS) && !IS_OBSTACLE(c))
#define IN_AISLE(c) (((c) == 10) || ((c) == 11))
#define IS_START_CELL(c) (((c) == 0) || ((c) == 8) || ((c) == 16))
#define IS_PICK_CELL(c) (((c) == 5) || ((c) == 29))
/* A home cell belongs to its Robot; other Robots must route around it. */
#define WALKABLE_FOR(rid,c) (WALKABLE(c) && (!IS_START_CELL(c) || ((c) == HOME_CELL(rid))))

/* Four-neighbour adjacency, excluding row wrap-around. */
#define ADJ(a,b) ( \
    ((((a) / GRID_W) == ((b) / GRID_W)) && (((a) + 1 == (b)) || ((b) + 1 == (a)))) || \
    ((((a) % GRID_W) == ((b) % GRID_W)) && (((a) + GRID_W == (b)) || ((b) + GRID_W == (a)))) \
)

#define ENTRY_DIR(from_cell) ( \
    (((from_cell) == CELL_AISLE_WEST) * AISLE_FORWARD) + \
    (((from_cell) == CELL_AISLE_EAST) * AISLE_BACKWARD) \
)

/* robot_pos[] is the single source of truth for occupancy. */
#define CELL_FREE_FOR(rid,cell) ( \
    (((rid) == 0) || (robot_pos[0] != (cell))) && \
    (((rid) == 1) || (robot_pos[1] != (cell))) && \
    (((rid) == 2) || (robot_pos[2] != (cell))) \
)

/* When entering the aisle, all robots already inside must have the same direction. */
#define AISLE_DIR_SAFE_FOR(rid,from_cell) ( \
    (((rid) == 0) || !IN_AISLE(robot_pos[0]) || (robot_dir[0] == ENTRY_DIR(from_cell))) && \
    (((rid) == 1) || !IN_AISLE(robot_pos[1]) || (robot_dir[1] == ENTRY_DIR(from_cell))) && \
    (((rid) == 2) || !IN_AISLE(robot_pos[2]) || (robot_dir[2] == ENTRY_DIR(from_cell))) \
)

/* Normal distributed-first P2P negotiation.
 * Every Robot reads the same stable snapshot (robot_pos[] and pending_next[]).
 * No Robot reads another Robot's robot_next[] while grants are being written. */
inline p2p_can_move(rid, from_cell, to_cell, allowed) {
    d_step {
        allowed = true;

        /* Reject invalid cells and prevent a Robot from using another
         * Robot's home cell as a waypoint. */
        if
        :: (to_cell == NO_CELL || !WALKABLE_FOR(rid,to_cell) || !ADJ(from_cell,to_cell)) ->
            allowed = false
        :: else -> skip
        fi;

        /* The transit network is protected by a single TC-owned token.
         * A Robot outside the network may enter only after TC grants it. */
        if
        :: (allowed && IN_TRANSIT_ZONE(to_cell) && transit_owner != rid) ->
            allowed = false
        :: else -> skip
        fi;

        /* Conservative cell-level mutual exclusion: no move into a cell that
         * is occupied at the beginning of this turn, even if its owner plans
         * to leave in this same turn. This also prohibits direct swaps. */
        if
        :: (allowed && !CELL_FREE_FOR(rid,to_cell)) -> allowed = false
        :: else -> skip
        fi;

        if
        :: allowed ->
            for (j : 0 .. NUM_ROBOTS-1) {
                if
                :: (j != rid) ->
                    /* Same target: compare priority only between Robots
                     * that are eligible to enter the target now.
                     * A Robot outside the protected transit network may have
                     * pending_next[j] == to_cell, but it cannot enter while
                     * another Robot owns transit_owner. Letting that blocked
                     * request preempt the token owner creates circular wait:
                     * owner waits for the cell while entrant waits for token.
                     */
                    if
                    :: (pending_next[j] == to_cell &&
                        HAS_HIGHER_PRIORITY(j,rid) &&
                        !(IN_TRANSIT_ZONE(to_cell) && transit_owner == rid)) ->
                        allowed = false
                    :: else -> skip
                    fi;

                    /* Do not enter opposite to an existing aisle occupant. */
                    if
                    :: (IN_AISLE(to_cell) && !IN_AISLE(from_cell) &&
                        IN_AISLE(robot_pos[j]) &&
                        robot_dir[j] != ENTRY_DIR(from_cell)) ->
                        allowed = false
                    :: else -> skip
                    fi;

                    /* Two opposite-direction entries in the same turn are
                     * resolved with the same waiting-time/distance policy. */
                    if
                    :: (IN_AISLE(to_cell) && !IN_AISLE(from_cell) &&
                        !IN_AISLE(robot_pos[j]) &&
                        pending_next[j] != NO_CELL &&
                        IN_AISLE(pending_next[j]) &&
                        ENTRY_DIR(robot_pos[j]) != ENTRY_DIR(from_cell) &&
                        HAS_HIGHER_PRIORITY(j,rid) &&
                        !(IN_TRANSIT_ZONE(to_cell) && transit_owner == rid)) ->
                        allowed = false
                    :: else -> skip
                    fi
                :: else -> skip
                fi
            }
        :: else -> skip
        fi
    }
}

/* Directional neighbour lookup used by BFS. d: 0=N, 1=S, 2=E, 3=W. */
inline next_cell(c, d, result) {
    if
    :: (d == 0 && c >= GRID_W) -> result = c - GRID_W
    :: (d == 1 && c < (NUM_CELLS - GRID_W)) -> result = c + GRID_W
    :: (d == 2 && (c % GRID_W) < (GRID_W - 1)) -> result = c + 1
    :: (d == 3 && (c % GRID_W) > 0) -> result = c - 1
    :: else -> result = NO_CELL
    fi
}

inline init_environment(k) {
    for (k : 0 .. NUM_ROBOTS-1) {
        robot_dir[k] = AISLE_FREE
    }
}

/* Static-map checks. The geometry is encoded by constants/macros, so a
 * 32x32 adjacency matrix is not stored or rechecked at runtime. */
inline validate_environment() {
    assert(WALKABLE(0));
    assert(WALKABLE(8));
    assert(WALKABLE(16));
    assert(WALKABLE(5));
    assert(WALKABLE(10));
    assert(WALKABLE(11));
    assert(WALKABLE(29));
    assert(WALKABLE(CELL_STATION));
    assert(!WALKABLE(2));
    assert(!WALKABLE(3));
    assert(!WALKABLE(6));
    assert(!WALKABLE(7));
    assert(!WALKABLE(18));
    assert(!WALKABLE(19));
    assert(!WALKABLE(26));
    assert(!WALKABLE(27));
    assert(!WALKABLE(30));
    assert(!WALKABLE(31));
    assert(ENTRY_DIR(9) == AISLE_FORWARD);
    assert(ENTRY_DIR(12) == AISLE_BACKWARD);
    assert(ADJ(9,10));
    assert(ADJ(10,11));
    assert(ADJ(11,12));
    assert(!ADJ(7,8));
}

/* Environment is the only component that commits physical position changes.
 * The Robot passes an already approved move from the negotiation phase. */
inline env_move(rid, from_cell, to_cell) {
    atomic {
        assert(robot_pos[rid] == from_cell);
        assert(WALKABLE_FOR(rid,to_cell));
        assert(ADJ(from_cell,to_cell));
        assert(CELL_FREE_FOR(rid,to_cell));

        /* Every transit-zone occupant must own the reservation. */
        if
        :: IN_TRANSIT_ZONE(from_cell) -> assert(transit_owner == rid)
        :: else -> skip
        fi;
        if
        :: IN_TRANSIT_ZONE(to_cell) -> assert(transit_owner == rid)
        :: else -> skip
        fi;

        /* The only legal exits from the shared transit network are the
         * moving Robot's own home cell or one of the two picking cells. */
        if
        :: (IN_TRANSIT_ZONE(from_cell) && !IN_TRANSIT_ZONE(to_cell)) ->
            assert(transit_owner == rid);
            assert(to_cell == HOME_CELL(rid) || IS_PICK_CELL(to_cell))
        :: else -> skip
        fi;

        /* Direct swaps are forbidden even if a future change weakens the
         * conservative occupied-cell rule in p2p_can_move(). */
        assert(!((robot_next[0] == robot_pos[1]) && (robot_next[1] == robot_pos[0])));
        assert(!((robot_next[0] == robot_pos[2]) && (robot_next[2] == robot_pos[0])));
        assert(!((robot_next[1] == robot_pos[2]) && (robot_next[2] == robot_pos[1])));

        if
        :: (IN_AISLE(to_cell) && !IN_AISLE(from_cell)) ->
            assert(ENTRY_DIR(from_cell) != AISLE_FREE);
            assert(AISLE_DIR_SAFE_FOR(rid,from_cell));
            robot_dir[rid] = ENTRY_DIR(from_cell)
        :: (IN_AISLE(from_cell) && !IN_AISLE(to_cell)) ->
            robot_dir[rid] = AISLE_FREE
        :: else -> skip
        fi;

        /* Release only after the Robot has physically left the network. */
        if
        :: (IN_TRANSIT_ZONE(from_cell) && !IN_TRANSIT_ZONE(to_cell)) ->
            transit_owner = NO_ROBOT
        :: else -> skip
        fi

        robot_pos[rid] = to_cell;
    }
}

#endif
