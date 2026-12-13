; keyboard-mouse.ahk - CapsLock toggles a mouse mode (AutoHotkey v2)
;
;   CapsLock          mouse mode on / off (pointer gets a blue outline while on; see make-cursor.ps1)
;   Ctrl+CapsLock     switch hands (remembered across restarts)
;   In mouse mode:                   right hand        left hand
;     move   left / up / down / right   J K L ;           A S D F     (speeds up while held)
;     slow, precise moves (hold)        A                 ;
;     scroll left / up / down / right   Z X C V           M , . /     (Z = Y on Czech QWERTZ)
;     left / double / right click       F D S             J K L       (hold left click to drag)
;       double key held longer = middle click (hold to drag); swap with SHORT_IS_DOUBLE
;   Any other letter or digit leaves mouse mode and is typed as usual
;   Ctrl + a key passes through in mouse mode (Ctrl+C/V), except clicks: Ctrl+click
;   Shift+CapsLock    real Caps Lock
;   Ctrl+Alt+F12      pause / resume this script
;
; Keys are physical positions (scan codes, US labels above), so they work on any layout.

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
MOVE_SLOW        := 1      ; px per tick while the slow key is held
SCROLL_MS        := 50     ; ms between wheel notches while a scroll key is held
EXIT_AFTER_CLICK := false  ; leave mouse mode after a left click
DOUBLE_CLICK_MS  := 300    ; ...but wait this long, so a second click still makes a double-click
LONG_PRESS_MS    := 250    ; double key held at least this long counts as a long press
SHORT_IS_DOUBLE  := true   ; double key: short = double-click, long = middle click; false = the other way round
CURSOR_FILE      := A_ScriptDir "\keyboard-mouse.cur"   ; pointer shown in mouse mode
CURSOR_IDS       := [32512, 32513, 32649]               ; replaces: arrow, text I-beam, link hand
SETTINGS_KEY     := "HKCU\Software\keyboard-mouse"      ; remembers the chosen hand

; ---- physical keys per hand: role -> scan code ----
HANDS := Map(
    ; scrolling is on the other hand than moving, together with the clicks
    "right", Map("left", "sc024", "up", "sc025", "down", "sc026", "right", "sc027"    ; J K L ;
               , "sLeft", "sc02C", "sUp", "sc02D", "sDown", "sc02E", "sRight", "sc02F" ; Z X C V
               , "L", "sc021", "D", "sc020", "R", "sc01F", "slow", "sc01E"),         ; F D S, A
    "left",  Map("left", "sc01E", "up", "sc01F", "down", "sc020", "right", "sc021"    ; A S D F
               , "sLeft", "sc032", "sUp", "sc033", "sDown", "sc034", "sRight", "sc035" ; M , . /
               , "L", "sc024", "D", "sc025", "R", "sc026", "slow", "sc027"))         ; J K L, ;
ROLES := Map()                      ; hand -> (scan code -> role)
for hand, keys in HANDS {
    ROLES[hand] := Map(), ROLES[hand].CaseSense := false
    for role, sc in keys
        ROLES[hand][sc] := role
}

; ---- state ----
hand := RegRead(SETTINGS_KEY, "Hand", "right")
if !HANDS.Has(hand)
    hand := "right"
K := HANDS[hand]
mouseMode := false, moving := false, moveStartAt := 0, lastScrollAt := 0
held := Map()                       ; "L"/"R" -> physical key holding that button
dblKey := "", dblDownAt := 0, dblLong := false  ; double/middle key while held; its long-press action fired
SetPointer(false)                   ; undo a pointer left over if the script was killed
OnExit((*) => (SetPointer(false), 0))   ; must return 0, or the exit is cancelled

; mouse keys of the active hand; with Ctrl held only the clicks (Ctrl+click), so Ctrl+C/V etc. still work
IsButton(role) => role = "L" || role = "R" || role = "D"
KeyOf(hk) => RegExReplace(hk, "^[~*$]+")        ; "~*sc024" -> "sc024"
RoleOf(hk) => ROLES[hand].Get(KeyOf(hk), "")
HotIf (hk) => mouseMode && (r := RoleOf(hk)) != "" && (IsButton(r) || !GetKeyState("Ctrl"))
for _, keys in HANDS
    for role, sc in keys
        try Hotkey "*" sc, OnMouseKey   ; try: the same key appears in both hands
HotIf

; any other letter or digit (no Ctrl/Alt/Win) leaves mouse mode and is typed as usual
ExitsMode(hk) => mouseMode && RoleOf(hk) = ""
    && !GetKeyState("Ctrl") && !GetKeyState("Alt") && !GetKeyState("LWin") && !GetKeyState("RWin")
HotIf ExitsMode
for range in [[0x02, 0x0B], [0x10, 0x19], [0x1E, 0x26], [0x2C, 0x32]]   ; 1-0, Q-P, A-L, Z-M
    Loop range[2] - range[1] + 1
        Hotkey "~*sc" Format("{:03X}", range[1] + A_Index - 1), (*) => SetMode(false)
HotIf

OnMouseKey(hk) {
    global dblKey, dblDownAt, dblLong
    r := RoleOf(hk)
    if r = "D" {                    ; Tick() decides short or long press; ignore key auto-repeat
        if dblKey = ""
            dblKey := KeyOf(hk), dblDownAt := A_TickCount, dblLong := false
    } else if IsButton(r)
        ButtonDown(r, KeyOf(hk))
    ; other keys: just swallowed; Tick() reads their physical state
}

; Caps Lock stays forced off, so a stray modifier can't switch it on; Shift+CapsLock is the only way to toggle it
SetCapsLockState "AlwaysOff"
*CapsLock:: {
    if GetKeyState("Shift")
        SetCapsLockState GetKeyState("CapsLock", "T") ? "AlwaysOff" : "AlwaysOn"
    else if GetKeyState("Ctrl")
        SwitchHand()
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

SwitchHand() {
    global hand, K, moving
    hand := hand = "right" ? "left" : "right"
    K := HANDS[hand], moving := false
    RegWrite hand, "REG_SZ", SETTINGS_KEY, "Hand"
    ToolTip hand = "left" ? "Mouse: left hand (ASDF move, JKL click)" : "Mouse: right hand (JKL; move, FDS click)"
    SetTimer () => ToolTip(), -1500
}

SetMode(on) {
    global mouseMode, moving, dblKey
    SetTimer ExitMode, 0
    mouseMode := on, moving := false, dblKey := ""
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

; double/middle key: short press acts on release, long press once the key has been held long enough
DblKeyTick() {
    global dblKey, dblLong
    if dblKey = ""
        return
    if !GetKeyState(dblKey, "P") {
        if !dblLong                 ; short press
            Send SHORT_IS_DOUBLE ? "{Blind}{Click 2}" : "{Blind}{MButton}"
        dblKey := ""                ; a held middle button is released by Tick() via `held`
    } else if !dblLong && A_TickCount - dblDownAt >= LONG_PRESS_MS {
        dblLong := true
        if SHORT_IS_DOUBLE
            ButtonDown("M", dblKey) ; middle button stays down while the key is held
        else
            Send "{Blind}{Click 2}"
    }
}

Tick() {
    global moving, moveStartAt, lastScrollAt
    DblKeyTick()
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
    if GetKeyState("Ctrl") {        ; Ctrl+key goes to the app, so don't move or scroll
        moving := false
        return
    }
    P(role) => GetKeyState(K[role], "P")
    dx := P("right") - P("left")
    dy := P("down") - P("up")
    if (dx || dy) {
        if !moving
            moving := true, moveStartAt := A_TickCount
        v := P("slow") ? MOVE_SLOW : Min(MOVE_MAX, MOVE_START + (A_TickCount - moveStartAt) * MOVE_ACCEL)
        MouseMove Round(dx * v), Round(dy * v), 0, "R"
    } else
        moving := false
    sx := P("sRight") - P("sLeft")
    sy := P("sDown") - P("sUp")
    if (sx || sy) && A_TickCount - lastScrollAt >= SCROLL_MS {
        lastScrollAt := A_TickCount
        if sy
            Send sy > 0 ? "{WheelDown}" : "{WheelUp}"
        if sx
            Send sx > 0 ? "{WheelRight}" : "{WheelLeft}"
    }
}
