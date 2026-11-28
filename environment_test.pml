/* tests/environment_test.pml 
 * 3 robots walk randomly on the map, moving only when MOVE_ALLOWED holds.
 * Checks: map is symmetric, no robot on shelves, 1 robot/cell, station cap 1, aisle direction.
 *
 * Safe run   : spin -a tests/environment_test.pml
 * Negative   : spin -a -DUNSAFE_ROBOTS tests/environment_test.pml   (robots ignore the guard;
 *              SPIN MUST report an assertion violation -> proves the checks can fail)
 */
#include "../environment.pml"

byte robot_pos[NUM_ROBOTS];

#include "../properties/environment_properties.pml"

#ifdef UNSAFE_ROBOTS
#define OK(id,k) (adj[robot_pos[id]*MAX_NEIGH+(k)] != NO_CELL)
#else
#define OK(id,k) (adj[robot_pos[id]*MAX_NEIGH+(k)] != NO_CELL && MOVE_ALLOWED(robot_pos[id], adj[robot_pos[id]*MAX_NEIGH+(k)]))
#endif

inline try_step(id, k) {
  atomic {
    OK(id,k) ->
      nxt = adj[robot_pos[id]*MAX_NEIGH+(k)];
      env_move(id, robot_pos[id], nxt);
      robot_pos[id] = nxt
  }
}

proctype Walker(byte id) {
  byte nxt;
end_walk:                       /* walkers loop forever: blocked here is a valid end state */
  do
  :: try_step(id, 0)
  :: try_step(id, 1)
  :: try_step(id, 2)
  :: try_step(id, 3)
  od
}

init {
  byte a, b;
  atomic {
    init_environment(a);
    check_map(a, b);
    for (a : 0 .. NUM_ROBOTS-1) { robot_pos[a] = a; cell_owner[a] = a }   /* start cells 0,1,2 */
    run Walker(0); run Walker(1); run Walker(2)
  }
}
