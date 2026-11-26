<# : Batch portion
@echo off & setlocal enabledelayedexpansion
title Shutdown timer
mode con: cols=60 lines=14

:main_menu
cls
call :clear_menu
set "menu[0]=Sleep"
set "menu[1]=Hibernate"
set "menu[2]=Shutdown"
set "menu[3]=Restart"
set "menu[4]=Additional"
set "default=0"

:: Draw the menu (PowerShell part of this file); the chosen index comes back as exit code
powershell -noprofile "iex (gc \"%~f0\" | out-string)"
set "choice=%ERRORLEVEL%"

if "%choice%"=="4" goto :additional
if "%choice%"=="0" set "action=sleep"
if "%choice%"=="1" set "action=hibernate"
if "%choice%"=="2" set "action=shutdown"
if "%choice%"=="3" set "action=restart"
set "verb=%action%"
if "%action%"=="shutdown" set "verb=shut down"

:: min_off stays empty if the user picked "Back to main menu"
call :select_time
if not defined min_off goto :main_menu
goto :countdown

:additional
cls
call :clear_menu
set "menu[0]=Shutdown (set in Windows)"
set "menu[1]=Restart (set in Windows)"
set "menu[2]=Abort all timers"
set "menu[3]=Back to main menu"
set "default=0"

powershell -noprofile "iex (gc \"%~f0\" | out-string)"
set "choice=%ERRORLEVEL%"

if "%choice%"=="2" goto :abort
if "%choice%"=="3" goto :main_menu
if "%choice%"=="0" (
    set "action=shutdown"
    set "verb=shut down"
    set "sw=s"
)
if "%choice%"=="1" (
    set "action=restart"
    set "verb=restart"
    set "sw=r"
)

call :select_time
if not defined min_off goto :additional
goto :schedule

:select_time
cls
call :clear_menu
set "min_off="
set "menu[0]=15 Minutes"
set "menu[1]=30 Minutes"
set "menu[2]=1 Hour"
set "menu[3]=Set another time"
set "menu[4]=Back to main menu"
set "default=0"

powershell -noprofile "iex (gc \"%~f0\" | out-string)"
set "time_choice=%ERRORLEVEL%"

if "%time_choice%"=="0" set "min_off=15"
if "%time_choice%"=="1" set "min_off=30"
if "%time_choice%"=="2" set "min_off=60"
if "%time_choice%"=="3" (
    cls
    call :ask_time
)
exit /b

:ask_time
:: Accept only a whole number from 1 to 1440 (24 h)
set "min_off="
set /p "min_off=Minutes (1-1440): "
echo !min_off!| findstr /r "^[1-9][0-9]*$" >nul || goto :bad_time
if not "!min_off:~4!"=="" goto :bad_time
if !min_off! GTR 1440 goto :bad_time
exit /b

:bad_time
echo Enter a whole number from 1 to 1440.
goto :ask_time

:clear_menu
:: Remove old menu items so a shorter menu does not show leftovers
for /f "delims==" %%V in ('set menu[ 2^>nul') do set "%%V="
exit /b

:: ---------------- WINDOWS-SCHEDULED TIMERS ----------------
:schedule
cls
color B
set /a sec_off=min_off*60
:: Cancel any earlier scheduled shutdown/restart, otherwise Windows refuses the new one
shutdown /a >nul 2>&1
:: /f closes running programs without asking (unsaved data is lost)
shutdown /%sw% /f /t %sec_off%
if errorlevel 1 (
    echo Could not schedule the timer.
    pause
    exit
)
echo Scheduled in Windows: %verb% in %min_off% min.
echo To cancel, run this file again and choose
echo Additional - Abort all timers.
echo This window is no longer needed and will close in 5 seconds.
timeout /t 5
exit

:abort
cls
color A
:: shutdown /a returns an error if nothing is scheduled
shutdown /a >nul 2>&1
if errorlevel 1 (
    echo No shutdown or restart is scheduled in Windows.
) else (
    echo Scheduled shutdown/restart canceled.
)
echo Countdown windows are not affected: close them to cancel.
timeout /t 5
exit

:: ---------------- COUNTDOWN IN THIS WINDOW ----------------
:countdown
mode con: cols=32 lines=4
title %action% timer
color B
set /a TOTAL=min_off*60
set /a timeleft=TOTAL

:: PowerShell "1-second wait that listens for Space": syncs to the system clock
:: (no drift from PowerShell startup), prints SPACE and exits early on Space
set "WAIT_CMD=$w=1000-(Get-Date).Millisecond; $t=[Diagnostics.Stopwatch]::StartNew(); while($t.ElapsedMilliseconds -lt $w){ if([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Spacebar'){ 'SPACE'; break }; Start-Sleep -Milliseconds 50 }"

:loop
cls
set /a minutes=timeleft/60
set /a seconds=timeleft%%60
:: Pad seconds with a leading zero (5 -> 05)
set "seconds=0!seconds!"

echo PC will %verb% in %min_off% min
echo Time left: !minutes!:!seconds:~-2!
echo Press Space to reset timer

if !timeleft! LEQ 0 goto :do_%action%

set "key="
for /f "usebackq delims=" %%K in (`powershell -NoProfile -Command "%WAIT_CMD%"`) do set "key=%%K"

if "!key!"=="SPACE" (
    set /a timeleft=TOTAL
    goto :loop
)

set /a timeleft-=1
goto :loop

:: shutdown.exe has no switch for sleep ("/h" is hibernate), so sleep
:: calls the Windows SetSuspendState function through PowerShell.
:do_sleep
powershell -NoProfile -Command "Add-Type -AssemblyName System.Windows.Forms; [System.Windows.Forms.Application]::SetSuspendState('Suspend', $false, $false)"
exit

:do_hibernate
shutdown /h
exit

:do_shutdown
shutdown /s /f /t 0
exit

:do_restart
shutdown /r /f /t 0
exit

: end batch / begin PowerShell hybrid chimera #>

$menutitle = "+++Shutdown timer+++"
$menuprompt = "Use the arrow keys. Hit Enter to select."

# Collect menu[N] variables set by the batch part, track the widest line
$maxlen = $menuprompt.length + 6
$menu = gci env: | ?{ $_.Name -match "^menu\[\d+\]$" -and $_.Value.trim() } | %{
    $_.Value.trim()
    $len = $_.Value.trim().Length + 6
    if ($len -gt $maxlen) { $maxlen = $len }
}
[int]$selection = $env:default
$h = $Host.UI.RawUI.WindowSize.Height
$w = $Host.UI.RawUI.WindowSize.Width
$xpos = [math]::floor(($w - ($maxlen + 5)) / 2)
$ypos = [math]::floor(($h - ($menu.Length + 4)) / 3)

# Save the screen area under the menu so it can be restored on exit
$offY = [console]::WindowTop
$rect = New-Object Management.Automation.Host.Rectangle `
    0,$offY,($w - 1),($offY+$ypos+$menu.length+4)
$buffer = $Host.UI.RawUI.GetBufferContents($rect)

function destroy {
    $coords = New-Object Management.Automation.Host.Coordinates 0,$offY
    $Host.UI.RawUI.SetBufferContents($coords,$buffer)
}

# Wait for: arrows (37-40), Enter (13) or a digit key matching a menu item
function getKey {
    while (-not ((37..40 + 13 + 48..(47 + $menu.length)) -contains $x)) {
        $x = $Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').VirtualKeyCode
    }
    $x
}

function WriteTo-Pos ([string]$str, [int]$x = 0, [int]$y = 0,
    [string]$bgc = [console]::BackgroundColor, [string]$fgc = [Console]::ForegroundColor) {
    if($x -ge 0 -and $y -ge 0 -and $x -le [Console]::WindowWidth -and
        $y -le [Console]::WindowHeight) {
        $saveY = [console]::CursorTop
        $offY = [console]::WindowTop
        [console]::setcursorposition($x,$offY+$y)
        Write-Host $str -b $bgc -f $fgc -nonewline
        [console]::setcursorposition(0,$saveY)
    }
}

function center([string]$what) {
    $what = "    $what  "
    $lpad = " " * [math]::max([math]::floor(($maxlen - $what.length) / 2), 0)
    $rpad = " " * [math]::max(($maxlen - $what.length - $lpad.length), 0)
    WriteTo-Pos "$lpad   $what   $rpad" $xpos $line gray magenta
}

# Draw the menu; returns 1 so the while loop below keeps running
function menu {
    $line = $ypos
    center $menutitle
    $line++
    center " "
    $line++

    for ($i=0; $item = $menu[$i]; $i++) {
        $rtpad = " " * ($maxlen - $item.length)
        if ($i -eq $selection) {
            WriteTo-Pos "  > $item <$rtpad" $xpos ($line++) magenta gray
        } else {
            WriteTo-Pos " $i`: $item  $rtpad" $xpos ($line++) gray magenta
        }
    }
    center " "
    $line++
    center $menuprompt
    1
}

while (menu) {
    [int]$key = getKey

    switch ($key) {
        # Up or left
        { $_ -in 37,38 } { if ($selection) { $selection-- }; break }
        # Down or right
        { $_ -in 39,40 } { if ($selection -lt ($menu.length - 1)) { $selection++ }; break }
        # Enter or a digit: digit jumps to that item; the selection becomes the exit code
        default { if ($key -gt 13) { $selection = $key - 48 }; destroy; exit($selection) }
    }
}