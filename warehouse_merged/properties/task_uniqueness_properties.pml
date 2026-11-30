/*
 * Vinh's P02 - Task Uniqueness.
 * Each task can be successfully assigned no more than once.
 * Task Manager increments assignment_count only for an accepted claim.
 */

//task uniqueness
ltl p02_task01_unique {
    [] (assignment_count[TASK_01] <= 1)
}

ltl p02_task02_unique {
    [] (assignment_count[TASK_02] <= 1)
}
