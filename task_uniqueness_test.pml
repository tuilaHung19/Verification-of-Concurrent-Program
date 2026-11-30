/* tests/task_uniqueness_test.pml -- P02 Task Uniqueness
 * 3 robots each send ONE claim for a nondeterministically chosen task (2 tasks).
 * The Task Manager below is a STUB so this file runs alone.
 * TODO (when merged): replace the stub, the channels and the shared variables with
 *   protocol.pml (Dung), task_manager.pml (Hung) and common.pml -- the ltl + Robot stay.
 *
 * Verify : spin -a tests/task_uniqueness_test.pml
 *          gcc -DSAFETY -o pan pan.c && ./pan -N p02_unique
 * Negative: spin -a -DBUGGY_TM tests/task_uniqueness_test.pml   (TM skips the AVAILABLE check;
 *           P02 MUST fail when two robots pick the same task)
 */
#define NUM_ROBOTS 3
#define NUM_TASKS  2
#define NO_ROBOT   255
#define NO_TASK    255

mtype = { AVAILABLE, ASSIGNED, IN_PROGRESS, COMPLETED };

mtype task_status[NUM_TASKS];
byte  task_owner[NUM_TASKS];
byte  robot_task[NUM_ROBOTS] = NO_TASK;   /* initialised at declaration: LTL starts before init runs */

chan claim_request = [NUM_ROBOTS] of { byte, byte };   /* robot_id, task_id */
chan claim_reply[NUM_ROBOTS] = [1] of { bool };        /* true = ACCEPTED, false = REJECTED */

#define HOLDERS(t) ((robot_task[0] == (t)) + (robot_task[1] == (t)) + (robot_task[2] == (t)))

/* P02: a task is held by at most one robot at any time */
ltl p02_unique { [] (HOLDERS(0) <= 1 && HOLDERS(1) <= 1) }

proctype TaskManagerStub() {
  byte rid, tid;
end_tm:
  do
  :: claim_request ? rid, tid ->
     atomic {                                         /* A04: claims handled atomically */
#ifdef BUGGY_TM
       task_status[tid] = ASSIGNED; task_owner[tid] = rid; claim_reply[rid] ! true
#else
       if
       :: task_status[tid] == AVAILABLE ->
            task_status[tid] = ASSIGNED; task_owner[tid] = rid; claim_reply[rid] ! true
       :: else -> claim_reply[rid] ! false
       fi
#endif
     }
  od
}

proctype TestRobot(byte id) {
  byte t; bool ok;
  select(t : 0 .. NUM_TASKS-1);                       /* any task: no distance / ID rule (A04) */
  claim_request ! id, t;
  claim_reply[id] ? ok;
  if
  :: ok -> robot_task[id] = t; assert(task_owner[t] == id)
  :: else -> skip
  fi
}

init {
  byte i;
  atomic {
    for (i : 0 .. NUM_TASKS-1)  { task_status[i] = AVAILABLE; task_owner[i] = NO_ROBOT }
    for (i : 0 .. NUM_ROBOTS-1) { robot_task[i] = NO_TASK }
    run TaskManagerStub();
    run TestRobot(0); run TestRobot(1); run TestRobot(2)
  }
}
