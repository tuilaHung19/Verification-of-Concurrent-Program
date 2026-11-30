/*
 * task_protocol.pml
 * Robot -> Task Manager request format: event, robot_id, task_id.
 * Replies are written to tm_reply[robot_id] in common.pml.
 */
chan tm_request = [NUM_ROBOTS] of { mtype, byte, byte };
