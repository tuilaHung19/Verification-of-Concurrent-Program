@echo off
setlocal EnableExtensions
cd /d "%~dp0"

set "MAXDEPTH=100000"
set /a TOTAL=0
set /a PASS=0
set /a FAIL=0
set /a INCOMPLETE=0
set /a REVIEW=0

if not exist "main.pml" (
    echo ERROR: main.pml was not found. Put this BAT beside all PML files.
    pause
    exit /b 1
)
if not exist "properties.pml" (
    echo ERROR: properties.pml was not found.
    pause
    exit /b 1
)
where spin >nul 2>&1
if errorlevel 1 (
    echo ERROR: SPIN was not found in PATH.
    echo Add the folder containing spin.exe to PATH, then run this BAT again.
    pause
    exit /b 1
)
where gcc >nul 2>&1
if errorlevel 1 (
    echo ERROR: GCC was not found in PATH.
    echo Install/use MinGW or MSYS2 and add the folder containing gcc.exe to PATH.
    pause
    exit /b 1
)

if not exist "logs" mkdir "logs"

echo ============================================================
echo  WAREHOUSE ROBOT - FULL PROMELA/SPIN PROPERTY VERIFICATION
echo ============================================================
echo.
echo [1/2] Generating pan.c from main.pml ...
spin -a main.pml
if errorlevel 1 (
    echo ERROR: spin -a failed. Check the PML source and include files.
    pause
    exit /b 1
)

echo.
echo [2/2] Compiling pan.exe ...
gcc -O2 -DNFAIR=3 -o pan.exe pan.c
if errorlevel 1 (
    echo ERROR: GCC compilation failed.
    pause
    exit /b 1
)

echo.
echo Running all 20 named LTL claims. Individual logs: .\logs\
echo Fairness (-f) is enabled for eventuality/liveness claims P04, P05, P06 and R01.
echo.

rem P01-P03: safety properties (no weak-fairness filter)
call :run_plain p01_collision_avoidance
call :run_plain p02_task01_unique
call :run_plain p02_task02_unique
call :run_plain p03_mutual_exclusion_aisle_safety

rem P04: traffic-coordinator intervention liveness
call :run_fair p04_tc_intervention_r0
call :run_fair p04_tc_intervention_r1
call :run_fair p04_tc_intervention_r2

rem P05: task completion liveness
call :run_fair p05_task01
call :run_fair p05_task02

rem P06: starvation-freedom liveness
call :run_fair p06_starvation_free_r0
call :run_fair p06_starvation_free_r1
call :run_fair p06_starvation_free_r2

rem P07: exactly-once completion and terminality
call :run_plain p07_task01_count
call :run_plain p07_task02_count
call :run_plain p07_task01_terminal
call :run_plain p07_task02_terminal

rem P08: transit-network reservation safety
call :run_plain p08_shared_transit_zone_exclusive

rem R01: return-to-start liveness
call :run_fair r01_return_to_start_r0
call :run_fair r01_return_to_start_r1
call :run_fair r01_return_to_start_r2

echo.
echo ============================================================
echo SUMMARY
echo ============================================================
echo Total claims : %TOTAL%
echo PASS          : %PASS%
echo FAIL          : %FAIL%
echo INCOMPLETE    : %INCOMPLETE%
echo REVIEW        : %REVIEW%
echo.
echo Full output for each claim is saved in the logs folder.
echo A claim is PASS only when its log reports "errors: 0" and the search completed.
echo Acceptance cycle / errors greater than zero means FAIL.
echo Search not completed / depth limit means INCOMPLETE, not PASS.
echo.
pause
exit /b 0

:run_plain
echo [CHECK] %~1
pan.exe -a -N %~1 -m%MAXDEPTH% > "logs\%~1.log" 2>&1
call :summarize %~1
exit /b 0

:run_fair
echo [CHECK + WEAK FAIRNESS] %~1
pan.exe -a -f -N %~1 -m%MAXDEPTH% > "logs\%~1.log" 2>&1
call :summarize %~1
exit /b 0

:summarize
set /a TOTAL+=1
findstr /I /C:"Search not completed" /C:"max search depth too small" "logs\%~1.log" >nul
if not errorlevel 1 (
    echo   [INCOMPLETE] %~1 -- see logs\%~1.log
    set /a INCOMPLETE+=1
    exit /b 0
)
findstr /I /C:"errors: 0" "logs\%~1.log" >nul
if not errorlevel 1 (
    echo   [PASS] %~1
    set /a PASS+=1
    exit /b 0
)
findstr /I /C:"errors:" "logs\%~1.log" >nul
if not errorlevel 1 (
    echo   [FAIL] %~1 -- see logs\%~1.log
    set /a FAIL+=1
    exit /b 0
)
echo   [REVIEW] %~1 -- no final errors summary; see logs\%~1.log
set /a REVIEW+=1
exit /b 0
