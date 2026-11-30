/*
 * Standalone Environment test.
 * Three walkers move nondeterministically, but only through legal adjacent cells.
 */
#include "../common.pml"
#include "../environment.pml"
#include "../properties/environment_properties.pml"

inline try_step(id, direction, next_cell)
{
    next_cell = NEXT(robot_pos[id], direction);
    if
    :: next_cell != NO_CELL ->
        if
        :: MOVE_ALLOWED(robot_pos[id], next_cell) ->
            env_move(id, robot_pos[id], next_cell)
        :: else -> skip
        fi
    :: else -> skip
    fi
}

proctype Walker(byte id)
{
    byte next_cell;
end_walk:
    do
    :: try_step(id, 0, next_cell)
    :: try_step(id, 1, next_cell)
    :: try_step(id, 2, next_cell)
    :: try_step(id, 3, next_cell)
    od
}

init
{
    byte k;
    byte a;
    byte b;

    atomic {
        init_environment(k);
        check_map(a,b);

        robot_pos[0] = 0;
        robot_pos[1] = 6;
        robot_pos[2] = 12;

        cell_owner[0] = 0;
        cell_owner[6] = 1;
        cell_owner[12] = 2;

        run Walker(0);
        run Walker(1);
        run Walker(2)
    }
}
