; keyboard-mouse.ahk - CapsLock toggles a mouse mode (AutoHotkey v2)
;
;   CapsLock          mouse mode on / off (pointer gets a blue outline while on; see make-cursor.ps1)
;   In mouse mode:
;     J K L ;         move   left / up / down / right   (speeds up; hold A for slow/precise)
;     M , . /         scroll left / up / down / right
;     F D S           left / right / middle click       (hold F to drag)
;   Ctrl+M            passed through (Fluent Search Screen Search), also in mouse mode
;   Shift+CapsLock    real Caps Lock
;   Ctrl+Alt+F12      pause / resume this script
;
; Keys are physical positions (scan codes, US labels above), so they also work on Czech QWERTZ.

#Requires AutoHotkey v2.0
#SingleInstance Force
#UseHook true
InstallKeybdHook()
SendMode "Input"
CoordMode "Mouse", "Screen"
CoordMode "ToolTip", "Screen"
A_MaxHotkeysPerInterval := 1000

; ---- settings ----
TICK_MS          := 10
MOVE_START       := 3      ; px per tick when a move key is first pressed
MOVE_MAX         := 40     ; px per tick at full speed
MOVE_ACCEL       := 0.05   ; extra px per tick for every ms the key is held
MOVE_SLOW        := 1      ; px per tick while A is held
SCROLL_MS        := 50     ; ms between wheel notches while a scroll key is held
EXIT_AFTER_CLICK := false  ; leave mouse mode after a left click
DOUBLE_CLICK_MS  := 300    ; ...but wait this long, so a second F still makes a double-click
CURSOR_FILE      := A_ScriptDir "\keyboard-mouse.cur"   ; pointer shown in mouse mode
CURSOR_IDS       := [32512, 32513, 32649]               ; replaces: arrow, text I-beam, link hand

; ---- physical keys ----
K_LEFT := "sc024", K_UP := "sc025", K_DOWN := "sc026", K_RIGHT := "sc027"   ; J K L ;
S_LEFT := "sc032", S_UP := "sc033", S_DOWN := "sc034", S_RIGHT := "sc035"   ; M , . /
B_LEFT := "sc021", B_RIGHT := "sc020", B_MIDDLE := "sc01F"                  ; F D S
K_SLOW := "sc01E"                                                           ; A

; ---- state ----
mouseMode := false, moving := false, moveStartAt := 0, lastScrollAt := 0
held := Map()                       ; "L"/"R"/"M" -> physical key holding that button
SetPointer(false)                   ; undo a pointer left over if the script was killed
OnExit((*) => (SetPointer(false), 0))   ; must return 0, or the exit is cancelled

; in mouse mode, except Ctrl+M, which goes through to Fluent Search's Screen Search
HotIf (hk) => mouseMode && !(hk = "*" S_LEFT && GetKeyState("Ctrl"))
for sc in [K_LEFT, K_UP, K_DOWN, K_RIGHT, S_LEFT, S_DOWN, S_UP, S_RIGHT, K_SLOW]
    Hotkey "*" sc, (*) => 0         ; swallow the key; Tick() reads its physical state
Hotkey "*" B_LEFT,   (*) => ButtonDown("L", B_LEFT)
Hotkey "*" B_RIGHT,  (*) => ButtonDown("R", B_RIGHT)
Hotkey "*" B_MIDDLE, (*) => ButtonDown("M", B_MIDDLE)
HotIf

; Caps Lock stays forced off, so a stray modifier can't switch it on; Shift+CapsLock is the only way to toggle it
SetCapsLockState "AlwaysOff"
*CapsLock:: {
    if GetKeyState("Shift")
        SetCapsLockState GetKeyState("CapsLock", "T") ? "AlwaysOff" : "AlwaysOn"
    else
        SetMode(!mouseMode)
}

#SuspendExempt
^!F12:: {
    SetMode(false)
    Suspend -1
    ToolTip A_IsSuspended ? "keyboard-mouse paused" : "keyboard-mouse on"
    SetTimer () => ToolTip(), -1000
}
#SuspendExempt false

SetMode(on) {
    global mouseMode, moving
    SetTimer ExitMode, 0
    mouseMode := on, moving := false
    SetPointer(on)
    if on
        SetTimer Tick, TICK_MS      ; Tick() stops itself once mode is off and no button is held
}

; Swap the system pointers for the outlined one; drawn by Windows itself, so it never lags.
SetPointer(on) {
    if !on                          ; SPI_SETCURSORS: reload the user's normal pointers
        return DllCall("SystemParametersInfoW", "UInt", 0x57, "UInt", 0, "Ptr", 0, "UInt", 0)
    for id in CURSOR_IDS            ; SetSystemCursor takes ownership, so load a fresh copy each time
        if h := DllCall("LoadCursorFromFileW", "Str", CURSOR_FILE, "Ptr")
            DllCall("SetSystemCursor", "Ptr", h, "UInt", id)
}

ExitMode() => SetMode(false)

ButtonDown(btn, sc) {
    if held.Has(btn)                ; key auto-repeat
        return
    SetTimer ExitMode, 0            ; second click of a double-click keeps the mode on
    held[btn] := sc
    Send "{Blind}{" btn "Button down}"
}

Tick() {
    global moving, moveStartAt, lastScrollAt
    for btn, sc in held.Clone()     ; release buttons whose key is up
        if !GetKeyState(sc, "P") {
            Send "{Blind}{" btn "Button up}"
            held.Delete(btn)
            if btn = "L" && EXIT_AFTER_CLICK && mouseMode
                SetTimer ExitMode, -DOUBLE_CLICK_MS
        }
    if !mouseMode {
        if !held.Count
            SetTimer Tick, 0
        return
    }
    dx := GetKeyState(K_RIGHT, "P") - GetKeyState(K_LEFT, "P")
    dy := GetKeyState(K_DOWN, "P") - GetKeyState(K_UP, "P")
    if (dx || dy) {
        if !moving
            moving := true, moveStartAt := A_TickCount
        v := GetKeyState(K_SLOW, "P") ? MOVE_SLOW : Min(MOVE_MAX, MOVE_START + (A_TickCount - moveStartAt) * MOVE_ACCEL)
        MouseMove Round(dx * v), Round(dy * v), 0, "R"
    } else
        moving := false
    sx := GetKeyState(S_RIGHT, "P") - (GetKeyState(S_LEFT, "P") && !GetKeyState("Ctrl"))
    sy := GetKeyState(S_DOWN, "P") - GetKeyState(S_UP, "P")
    if (sx || sy) && A_TickCount - lastScrollAt >= SCROLL_MS {
        lastScrollAt := A_TickCount
        if sy
            Send sy > 0 ? "{WheelDown}" : "{WheelUp}"
        if sx
            Send sx > 0 ? "{WheelRight}" : "{WheelLeft}"
    }
}
