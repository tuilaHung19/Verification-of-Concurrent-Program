/* task_protocol.pml
 * Message fields: event, robot_id, task_id. 
 */

chan tm_request = [N_ROBOTS] of { mtype, byte, byte };