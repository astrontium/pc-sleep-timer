@echo off

:: SET YOUR CUSTOM TIME HERE IN MINUTES
set "TIMER_MINUTES=45"
:: ------------------------------------------

:: Delayed expansion lets us use !var! so variables update inside the loop
setlocal enabledelayedexpansion

mode con: cols=28 lines=4
title Sleep timer ( -.-) ...zzZ
color B

:: Convert minutes to seconds and start the countdown
set /a TOTAL=TIMER_MINUTES*60
set /a timeleft=TOTAL

:: PowerShell snippet used as a "1-second wait that listens for Space".
:: - Waits until the next whole second of the system clock, so the timer
::   does not drift even though PowerShell takes time to start.
:: - Polls the keyboard every 50 ms; any key other than Space is ignored.
:: - Prints SPACE and exits early if Space was pressed.
set "WAIT_CMD=$w=1000-(Get-Date).Millisecond; $t=[Diagnostics.Stopwatch]::StartNew(); while($t.ElapsedMilliseconds -lt $w){ if([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Spacebar'){ 'SPACE'; break }; Start-Sleep -Milliseconds 50 }"

:loop
cls

:: Split remaining seconds into minutes and seconds
:: (%% is how a single % operator is written inside a .bat file)
set /a minutes=timeleft/60
set /a seconds=timeleft%%60
:: Pad seconds with a leading zero (5 -> 05)
set "seconds=0!seconds!"

:: Show the status
echo PC will sleep in %TIMER_MINUTES% min
echo Time left: !minutes!:!seconds:~-2!
echo Press Space to reset timer

:: Time is up - run the action and close the window
if !timeleft! LEQ 0 goto action

:: Wait ~1 second; "key" becomes SPACE if Space was pressed during the wait
set "key="
for /f "usebackq delims=" %%K in (`powershell -NoProfile -Command "%WAIT_CMD%"`) do set "key=%%K"

:: Space pressed - restart the countdown and redraw immediately
if "!key!"=="SPACE" (
    set /a timeleft=TOTAL
    goto loop
)

:: No key - one second has passed
set /a timeleft-=1
goto loop

:action
:: ============================================================
:: HERE YOU  CAN CHOOSE WHAT ACTION WILL BE PERFORMED WHEN COUNTDOWN REACHES ZERO.
::
::   Sleep:      powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Application]::SetSuspendState('Suspend', $false, $false)"
::   Hibernate:  shutdown /h
::   Shut down:  shutdown /s /f /t 0
::
:: Notes on shutdown.exe switches:
::   /s    = shut down
::   /h    = hibernate
::   /r    = restart
::   /l    = log off the current user
::   /f    = force running programs to close (unsaved data is lost);
::           without it, a program with unsaved data can block shutdown
::   /t 0  = wait 0 seconds before the action (i.e. do it immediately)
::
:: shutdown.exe has no switch for sleep, so sleep is done by calling
:: the Windows SetSuspendState function through PowerShell.
:: ============================================================
powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Application]::SetSuspendState('Suspend', $false, $false)"
exit