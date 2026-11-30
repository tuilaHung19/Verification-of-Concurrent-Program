/* task_properties.pml
 * P05: Assigned task must eventually complete.
 * P07: Completed task must remain completed.
 */
ltl p05_task01 {
    [] (
        (task_status[TASK_01] == ASSIGNED || task_status[TASK_01] == IN_PROGRESS)
        -> <> (task_status[TASK_01] == COMPLETED)
    )
}

ltl p05_task02 {
    [] (
        (task_status[TASK_02] == ASSIGNED || task_status[TASK_02] == IN_PROGRESS)
        -> <> (task_status[TASK_02] == COMPLETED)
    )
}

ltl p07_task01_terminal {
    [] (
        task_status[TASK_01] == COMPLETED
        ->
        [] (task_status[TASK_01] == COMPLETED)
    )
}

ltl p07_task02_terminal {
    [] (
        task_status[TASK_02] == COMPLETED
        ->
        [] (task_status[TASK_02] == COMPLETED)
    )
}