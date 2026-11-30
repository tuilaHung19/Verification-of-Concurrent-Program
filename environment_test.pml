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
bool started = false;           /* set at the end of init; used by the properties */

#include "../properties/environment_properties.pml"

/* k = direction 0..3 (N,S,E,W); the target cell is NEXT(robot_pos[id], k) */
#ifdef UNSAFE_ROBOTS
#define OK(id,k) (NEXT(robot_pos[id],k) != NO_CELL)
#else
#define OK(id,k) (NEXT(robot_pos[id],k) != NO_CELL && MOVE_ALLOWED(robot_pos[id], NEXT(robot_pos[id],k)))
#endif

inline try_step(id, k) {
  atomic {
    OK(id,k) ->
      nxt = NEXT(robot_pos[id],k);
      env_move(id, robot_pos[id], nxt);
      robot_pos[id] = nxt
  }
}

proctype Walker(byte id) {
  byte nxt;
end_walk:                       /* walkers loop forever: blocked here is a valid end state */
  do
  :: try_step(id, 0)      /* north */
  :: try_step(id, 1)      /* south */
  :: try_step(id, 2)      /* east  */
  :: try_step(id, 3)      /* west  */
  od
}

init {
  byte a, b;
  atomic {
    init_environment(a);
    check_map(a, b);
    robot_pos[0] = 0; robot_pos[1] = 8; robot_pos[2] = 16;
    cell_owner[0] = 0; cell_owner[8] = 1; cell_owner[16] = 2;   /* start cells 0,8,16 */
    run Walker(0); run Walker(1); run Walker(2);
    started = true
  }
}
