/*
 * Hưng's task lifecycle properties.
 * P05: an assigned/in-progress task eventually completes.
 * P07: a task is counted as completed at most once and COMPLETED is terminal.
 */

// a task is eventually complete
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

// a task can only enter COMPLETED once
ltl p07_task01_count {
    [] (completed_count[TASK_01] <= 1)
}

ltl p07_task02_count {
    [] (completed_count[TASK_02] <= 1)
}

// once COMPLETE, always COMPLETE
ltl p07_task01_terminal {
    [] (
        task_status[TASK_01] == COMPLETED
        -> [] (task_status[TASK_01] == COMPLETED)
    )
}

ltl p07_task02_terminal {
    [] (
        task_status[TASK_02] == COMPLETED
        -> [] (task_status[TASK_02] == COMPLETED)
    )
}
