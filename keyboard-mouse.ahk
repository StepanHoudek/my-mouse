; keyboard-mouse.ahk - CapsLock toggles a mouse mode (AutoHotkey v2)
;
;   CapsLock          mouse mode on / off (while on: a blue dot in a screen corner, and the pointer
;                     gets a blue outline; see make-cursor.ps1)
;   Ctrl+CapsLock     switch hands (remembered across restarts)
;   In mouse mode:                   right hand        left hand
;     move   left / up / down / right   J K L ;           A S D F     (speeds up while held)
;     slow, precise moves (hold)        A                 ;           (slows down gradually)
;     scroll left / up / down / right   Z X C V           M , . /     (Z = Y on Czech QWERTZ)
;     left / double / right click       F D S             J K L       (hold left click to drag)
;       double key held longer = middle click (hold to drag); swap with SHORT_IS_DOUBLE
;   When you stop moving, the pointer snaps onto a small button within reach (tab close, toolbar icon...);
;     hold the slow key while stopping to skip it
;   Any other letter, digit or / leaves mouse mode and is typed as usual; mouse keys tapped at typing
;     speed just before it are typed too (a left click among them still clicked; a double or right
;     click stops it, as typing after one would replace a word or pick a menu item)
;   Mouse mode also ends after a click into a text field
;   Ctrl + a key passes through in mouse mode (Ctrl+C/V), except clicks: Ctrl+click
;   A left-button drag (with the mouse or in mouse mode) copies what it selected, except in terminals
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
DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")   ; physical pixels, same as UI Automation

; ---- settings ----
TICK_MS          := 10
MOVE_START       := 3      ; px per tick when a move key is first pressed
MOVE_MAX         := 40     ; px per tick at full speed
MOVE_ACCEL       := 0.05   ; extra px per tick for every ms the key is held
MOVE_SLOW        := 1      ; px per tick while the slow key is held
MOVE_DECEL       := 0.1    ; ...reached gradually: px per tick lost for every ms it is held (0.1: full speed to slow in 0.4 s)
SCROLL_MS        := 50     ; ms between wheel notches while a scroll key is held
EXIT_AFTER_CLICK := false  ; leave mouse mode after a left click
DOUBLE_CLICK_MS  := 300    ; ...but wait this long, so a second click still makes a double-click
TEXT_CLICK_EXIT  := true   ; leave mouse mode after a left/double click lands in a text field (same wait)
AUTO_COPY        := true   ; send Ctrl+C after every left-button drag, to copy what it selected
AUTO_COPY_DRAG   := 5      ; px the pointer must move with the button down to count as a drag
GroupAdd "noAutoCopy", "ahk_class ConsoleWindowClass"            ; terminals: Ctrl+C would stop the program,
GroupAdd "noAutoCopy", "ahk_class CASCADIA_HOSTING_WINDOW_CLASS" ;   and they copy on select themselves
GroupAdd "noAutoCopy", "ahk_exe mintty.exe"                      ;   (Windows Terminal, Git Bash, WezTerm,
GroupAdd "noAutoCopy", "ahk_exe wezterm-gui.exe"                 ;   Alacritty, PuTTY)
GroupAdd "noAutoCopy", "ahk_exe alacritty.exe"
GroupAdd "noAutoCopy", "ahk_exe putty.exe"
RETYPE_GAP_MS    := 350    ; mouse keys tapped this close together just before a letter that leaves
                           ;   mouse mode were typing: type them too (0 = off)
RETYPE_TAP_MS    := 200    ; ...a key held longer than this was a deliberate move, not a typed letter
LONG_PRESS_MS    := 250    ; double key held at least this long counts as a long press
SHORT_IS_DOUBLE  := true   ; double key: short = double-click, long = middle click; false = the other way round
CURSOR_FILE      := A_ScriptDir "\keyboard-mouse.cur"   ; pointer shown in mouse mode
CURSOR_IDS       := [32512, 32513, 32649]               ; replaces: arrow, text I-beam, link hand
SETTINGS_KEY     := "HKCU\Software\keyboard-mouse"      ; remembers the chosen hand
SNAP_ON_STOP     := true   ; on stopping, jump onto a small button within reach
SNAP_RADIUS      := 12     ; px (at 100% scaling): how close the pointer must be to the button
SNAP_MAX_SIZE    := 32     ; px (at 100% scaling): only buttons this small or smaller are snapped to
SNAP_DELAY_MS    := 60     ; stopped this long before snapping, so changing direction doesn't snap
DOT_SIZE         := 14     ; px (at 100% scaling): dot shown in a corner of the main screen in mouse mode (0 = none)
DOT_COLOR        := "1E90FF"
DOT_CORNER       := "BR"   ; TL, TR, BL or BR (bottom right: on the taskbar, by the clock)
DOT_MARGIN       := 6      ; px (at 100% scaling) from the screen edges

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
speed := 0, speedAt := 0            ; current move speed in px per tick, and when it was last updated
held := Map()                       ; "L"/"R" -> physical key holding that button
dblKey := "", dblDownAt := 0, dblLong := false  ; double/middle key while held; its long-press action fired
snapAt := 0                         ; when to look for a button to snap to (0 = not pending)
lastSnap := ""                      ; button last snapped to; not snapped back to until the pointer leaves it
clickX := 0, clickY := 0, clickAt := 0  ; where and when the last left click landed (for TEXT_CLICK_EXIT)
clickExit := ""                     ; mode about to end after that click: "always" (EXIT_AFTER_CLICK), "text" (if in a text field)
sel := {x: 0, y: 0}                 ; where the left button last went down, for AUTO_COPY
taps := []                          ; recent mouse key presses {sc, role, down, up, shift}, to retype them
SetPointer(false)                   ; undo a pointer left over if the script was killed
dot := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 -DPIScale")    ; E0x20: clicks pass through
dot.BackColor := DOT_COLOR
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

; any other letter, digit or / (no Ctrl/Alt/Win) leaves mouse mode and is typed as usual
ExitsMode(hk) => mouseMode && RoleOf(hk) = ""
    && !GetKeyState("Ctrl") && !GetKeyState("Alt") && !GetKeyState("LWin") && !GetKeyState("RWin")
HotIf ExitsMode
for range in [[0x02, 0x0B], [0x10, 0x19], [0x1E, 0x26], [0x2C, 0x32], [0x35, 0x35]]   ; 1-0, Q-P, A-L, Z-M, /
    Loop range[2] - range[1] + 1
        Hotkey "*sc" Format("{:03X}", range[1] + A_Index - 1), ExitAndType
HotIf

; Leave mouse mode and type the key, after any mouse keys that were really the start of the word.
; If a click was about to end the mode (into a text field), that click ended it: the keys up to it
; were mouse use, not typing, so only keys tapped after it are retyped.
ExitAndType(hk) {
    if clickExit = "always" || clickExit = "text" && IsTextFocusedAt(clickX, clickY)
        while taps.Length && taps[1].down <= clickAt
            taps.RemoveAt(1)
    typed := RetypeKeys()
    SetMode(false)
    if typed != ""
        Send typed                  ; not Blind: each key with the Shift state it was pressed with
    Send "{Blind}{" KeyOf(hk) "}"
}

; The mouse keys tapped at typing speed right before now, as Send keys; "" if there are none
; or if one of them double or right clicked: typing would replace the selected word or pick a menu
; item. A left click is fine: it at most moved the text cursor to the pointer.
RetypeKeys() {
    if !RETYPE_GAP_MS
        return ""
    now := A_TickCount, next := now, keys := ""
    i := taps.Length
    while i >= 1 {
        tp := taps[i--]
        ; up = 0 and the key released: the release came while the script was busy, so it was short
        heldFor := tp.up ? tp.up - tp.down : GetKeyState(tp.sc, "P") ? now - tp.down : 0
        if next - tp.down > RETYPE_GAP_MS || heldFor > RETYPE_TAP_MS
            break
        if tp.role = "D" || tp.role = "R"
            return ""
        keys := (tp.shift ? "+{" : "{") tp.sc "}" keys, next := tp.down
    }
    return keys
}

OnMouseKey(hk) {
    global dblKey, dblDownAt, dblLong
    r := RoleOf(hk)
    RecordTap(KeyOf(hk), r)
    if r = "D" {                    ; Tick() decides short or long press; ignore key auto-repeat
        if dblKey = ""
            dblKey := KeyOf(hk), dblDownAt := A_TickCount, dblLong := false
    } else if IsButton(r)
        ButtonDown(r, KeyOf(hk))
    ; other keys: just swallowed; Tick() reads their physical state
}

RecordTap(sc, role) {
    for tp in taps
        if tp.sc = sc && !tp.up     ; key auto-repeat
            return
    taps.Push({sc: sc, role: role, down: A_TickCount, up: 0, shift: GetKeyState("Shift")})
    if taps.Length > 20
        taps.RemoveAt(1)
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

; the real mouse's left button, for AUTO_COPY (the script's own clicks call SelDown/SelUp themselves)
~*LButton:: SelDown()
~*LButton Up:: SelUp()

#SuspendExempt
^!F12:: {
    SetMode(false)
    Suspend -1
    ToolTip A_IsSuspended ? "keyboard-mouse paused" : "keyboard-mouse on"
    SetTimer () => ToolTip(), -1000
}
#SuspendExempt false

SwitchHand() {
    global hand, K, moving, snapAt
    hand := hand = "right" ? "left" : "right"
    K := HANDS[hand], moving := false, snapAt := 0
    RegWrite hand, "REG_SZ", SETTINGS_KEY, "Hand"
    ToolTip hand = "left" ? "Mouse: left hand (ASDF move, JKL click)" : "Mouse: right hand (JKL; move, FDS click)"
    SetTimer () => ToolTip(), -1500
}

; Turns mouse mode on or off. Either way the recorded mouse keys are forgotten: only ExitAndType retypes them.
SetMode(on) {
    global mouseMode, moving, dblKey, snapAt, lastSnap, clickExit
    SetTimer ExitMode, 0
    SetTimer TextClickCheck, 0
    clickExit := ""
    mouseMode := on, moving := false, dblKey := "", snapAt := 0, lastSnap := ""
    taps.Length := 0
    SetPointer(on)
    ShowDot(on)
    if on
        SetTimer Tick, TICK_MS      ; Tick() stops itself once mode is off and no button is held
}

; The mouse mode dot: a round, click-through, always-on-top window in a corner of the main screen.
ShowDot(on) {
    if !DOT_SIZE
        return
    if !on
        return dot.Hide()
    MonitorGet MonitorGetPrimary(), &l, &t, &r, &b
    sz := Round(SnapPx(DOT_SIZE)), m := Round(SnapPx(DOT_MARGIN))
    x := InStr(DOT_CORNER, "R") ? r - m - sz : l + m
    y := InStr(DOT_CORNER, "B") ? b - m - sz : t + m
    dot.Show("NA x" x " y" y " w" sz " h" sz)
    WinSetRegion "0-0 W" sz " H" sz " E", dot
    WinSetTransparent 255, dot      ; makes it layered, which click-through needs
    KeepDotOnTop()
}

; Put the dot back above the taskbar, which comes to the top when clicked.
KeepDotOnTop() {                    ; HWND_TOPMOST; SWP_NOSIZE | SWP_NOMOVE | SWP_NOACTIVATE
    DllCall("SetWindowPos", "Ptr", dot.Hwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)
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
    global lastSnap, clickExit
    if held.Has(btn)                ; key auto-repeat
        return
    lastSnap := ""                  ; the click may change what is on screen
    SetTimer ExitMode, 0            ; second click of a double-click keeps the mode on
    SetTimer TextClickCheck, 0
    clickExit := ""
    held[btn] := sc
    if btn = "L"
        SelDown()
    Send "{Blind}{" btn "Button down}"
}

; ---- auto copy: after a left-button drag, send Ctrl+C to copy what it selected ----
SelDown() {
    MouseGetPos &x, &y
    sel.x := x, sel.y := y
}

SelUp() {
    MouseGetPos &x, &y
    if AUTO_COPY && Abs(x - sel.x) + Abs(y - sel.y) >= SnapPx(AUTO_COPY_DRAG)
        SetTimer CopySelection, -50 ; let the app finish selecting
}

CopySelection() {
    if GetKeyState("LButton") || GetKeyState("Alt") || GetKeyState("LWin") || GetKeyState("RWin")
        || WinActive("ahk_group noAutoCopy")
        return                      ; dragging again, a modifier drag that does something else, or a terminal
    Send "^c"
}

; double/middle key: short press acts on release, long press once the key has been held long enough
DblKeyTick() {
    global dblKey, dblLong
    if dblKey = ""
        return
    if !GetKeyState(dblKey, "P") {
        if !dblLong {               ; short press
            Send SHORT_IS_DOUBLE ? "{Blind}{Click 2}" : "{Blind}{MButton}"
            if SHORT_IS_DOUBLE
                AfterLeftClick()
        }
        dblKey := ""                ; a held middle button is released by Tick() via `held`
    } else if !dblLong && A_TickCount - dblDownAt >= LONG_PRESS_MS {
        dblLong := true
        if SHORT_IS_DOUBLE
            ButtonDown("M", dblKey) ; middle button stays down while the key is held
        else
            Send("{Blind}{Click 2}"), AfterLeftClick()
    }
}

; After a left or double click at x, y (default: the pointer): leave mouse mode, at once or if it
; landed in a text field (once a second click can no longer come).
AfterLeftClick(x := "", y := "") {
    global clickX, clickY, clickAt, clickExit
    if !mouseMode
        return
    if x = ""
        MouseGetPos &x, &y
    clickX := x, clickY := y, clickAt := A_TickCount
    if EXIT_AFTER_CLICK
        clickExit := "always", SetTimer(ExitMode, -DOUBLE_CLICK_MS)
    else if TEXT_CLICK_EXIT && !GetKeyState("Ctrl")
        clickExit := "text", SetTimer(TextClickCheck, -DOUBLE_CLICK_MS)
}

TextClickCheck() {
    global clickExit
    clickExit := ""
    if mouseMode && !held.Count && IsTextFocusedAt(clickX, clickY)
        SetMode(false)
}

; Whether keyboard focus is in a field you can type into and the point x, y is inside that field,
; so a click that only moved focus elsewhere (Chrome's new tab button focuses the address bar)
; doesn't count. A field is a Win32 text cursor (classic edits, Word, Chrome and Electron fields)
; or a UI Automation edit/document whose value isn't read-only.
IsTextFocusedAt(x, y) {
    if !GetUIA()
        return false
    try {
        ComCall(8, UIA, "Ptr*", &p := 0)                                    ; GetFocusedElement
        if !p
            return false
        el := ComValue(13, p)
        ComCall(43, el, "Ptr", rc := Buffer(16))                            ; get_CurrentBoundingRectangle
        if x < NumGet(rc, 0, "Int") || y < NumGet(rc, 4, "Int") || x >= NumGet(rc, 8, "Int") || y >= NumGet(rc, 12, "Int")
            return false
        info := Buffer(cb := 8 + 6 * A_PtrSize + 16, 0)                    ; GUITHREADINFO, foreground thread
        NumPut("UInt", cb, info)
        if DllCall("GetGUIThreadInfo", "UInt", 0, "Ptr", info) && NumGet(info, 8 + 5 * A_PtrSize, "Ptr")
            return true                                                     ; hwndCaret
        ComCall(21, el, "Int*", &type := 0)                                 ; get_CurrentControlType
        if type != 50004 && type != 50030                                   ; Edit, Document
            return false
        return BoolProp(el, 30043) && !BoolProp(el, 30046)  ; IsValuePatternAvailable, ValueIsReadOnly
    }
    return false
}

BoolProp(el, id) {
    ComCall(10, el, "Int", id, "Ptr", v := Buffer(24, 0))                   ; GetCurrentPropertyValue
    return NumGet(v, 0, "UShort") = 11 && NumGet(v, 8, "Short") != 0        ; VT_BOOL
}

Tick() {
    global moving, moveStartAt, lastScrollAt, snapAt, lastSnap, speed, speedAt
    DblKeyTick()
    for btn, sc in held.Clone()     ; release buttons whose key is up
        if !GetKeyState(sc, "P") {
            Send "{Blind}{" btn "Button up}"
            held.Delete(btn)
            if btn = "L"
                SelUp(), AfterLeftClick()
        }
    for tp in taps                  ; note when recorded presses end
        if !tp.up && !GetKeyState(tp.sc, "P")
            tp.up := A_TickCount
    if !mouseMode {
        if !held.Count
            SetTimer Tick, 0
        return
    }
    static dotAt := 0
    if DOT_SIZE && A_TickCount - dotAt >= 1000
        dotAt := A_TickCount, KeepDotOnTop()
    if GetKeyState("Ctrl") {        ; Ctrl+key goes to the app, so don't move or scroll
        moving := false, snapAt := 0
        return
    }
    P(role) => GetKeyState(K[role], "P")
    dx := P("right") - P("left")
    dy := P("down") - P("up")
    if (dx || dy) {
        if !moving
            moving := true, moveStartAt := A_TickCount, speed := P("slow") ? MOVE_SLOW : MOVE_START
        else {                      ; speed up while moving; with the slow key, slow down gradually
            dt := A_TickCount - speedAt
            speed := P("slow") ? Max(MOVE_SLOW, speed - dt * MOVE_DECEL) : Min(MOVE_MAX, speed + dt * MOVE_ACCEL)
        }
        speedAt := A_TickCount
        snapAt := 0
        MouseMove Round(dx * speed), Round(dy * speed), 0, "R"
        if IsObject(lastSnap) {     ; left the button snapped to last: it may be snapped to again
            MouseGetPos &mx, &my
            if DistToRect(lastSnap, mx, my) > SnapPx(SNAP_RADIUS)
                lastSnap := ""
        }
    } else {
        if moving && SNAP_ON_STOP && !P("slow") && !held.Count
            ; a short nudge may be a typed letter: wait until the next one could no longer come, as
            ; the button lookup keeps the script busy and would make that letter look too late to retype
            snapAt := A_TickCount + (A_TickCount - moveStartAt < RETYPE_TAP_MS
                ? Max(SNAP_DELAY_MS, RETYPE_GAP_MS) : SNAP_DELAY_MS)
        moving := false
        if snapAt && A_TickCount >= snapAt {
            snapAt := 0
            if !P("slow")
                SnapToButton()
        }
    }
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

; ---- snap on stop: find buttons near the pointer with UI Automation ----
SNAP_TYPES := Map(50000, 1, 50002, 1, 50005, 1, 50011, 1, 50013, 1, 50031, 1)
    ; Button, CheckBox, Hyperlink, MenuItem, RadioButton, SplitButton
ON_CLICKABLE := Map(50000, 1, 50002, 1, 50003, 1, 50004, 1, 50005, 1, 50011, 1, 50013, 1, 50031, 1)
    ; the same plus ComboBox and Edit: already on one of these, so don't snap away
UIA := ""                           ; created on first use; false if UI Automation is unavailable

SnapPx(px) => px * A_ScreenDPI / 96

; The CUIAutomation object, created on first use; false if UI Automation is unavailable.
GetUIA() {
    global UIA
    if UIA = ""
        try UIA := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
        catch
            UIA := false
    return UIA
}

; Jump onto the nearest small button within SNAP_RADIUS, unless the pointer is already on something clickable.
SnapToButton() {
    global lastSnap
    MouseGetPos &x, &y
    try best := FindSnapTarget(x, y, lastSnap)
    catch
        return
    if !IsObject(best)
        return
    MouseGetPos &x2, &y2            ; the lookups take a moment: don't snap if the user moved meanwhile
    if x2 != x || y2 != y || !mouseMode || GetKeyState(K["left"], "P") || GetKeyState(K["right"], "P")
        || GetKeyState(K["up"], "P") || GetKeyState(K["down"], "P")
        return
    lastSnap := best
    MouseMove (best.l + best.r) // 2, (best.t + best.b) // 2, 0
}

; The small button to snap to from point x, y: {type, l, t, r, b}, or "". Skips the button `skip`.
; Looks at the element under the point and 8 points around it, and inside those that are strips
; (a tab, a toolbar, a row): Chrome's tab close button only answers a hit test near its middle.
FindSnapTarget(x, y, skip := "") {
    under := ElementAt(x, y)
    if !IsObject(under) || ON_CLICKABLE.Has(under.type)
        return ""
    radius := SnapPx(SNAP_RADIUS), maxSize := SnapPx(SNAP_MAX_SIZE)
    found := [], seen := Map()
    AddHit(e) {
        if !IsObject(e) || seen.Has(k := e.l "," e.t "," e.r "," e.b)
            return
        seen[k] := 1
        found.Push(e)
        if e.b - e.t <= 3 * maxSize && e.r - e.l > 0
            for c in ChildrenOf(e.el)
                found.Push(c)
    }
    AddHit(under)
    Loop 8 {                        ; look around the point in 8 directions
        a := (A_Index - 1) * 0.785398163
        AddHit(ElementAt(Round(x + radius * Cos(a)), Round(y + radius * Sin(a))))
    }
    best := "", bestDist := radius + 1
    for e in found {
        if !SNAP_TYPES.Has(e.type)
            continue
        w := e.r - e.l, h := e.b - e.t
        if w <= 0 || h <= 0 || w > maxSize || h > maxSize
            continue
        if IsObject(skip) && e.l = skip.l && e.t = skip.t && e.r = skip.r && e.b = skip.b
            continue                ; the button just nudged away from
        if (d := DistToRect(e, x, y)) < bestDist
            best := e, bestDist := d
    }
    return best
}

; Distance from a point to a rectangle {l, t, r, b} (0 inside it).
DistToRect(e, x, y) {
    dx := Max(e.l - x, x - (e.r - 1), 0), dy := Max(e.t - y, y - (e.b - 1), 0)
    return Sqrt(dx * dx + dy * dy)
}

; The UI element at a screen point: {el, type, l, t, r, b}, or "" if there is none.
ElementAt(x, y) {
    if !GetUIA()
        return ""
    ComCall(7, UIA, "Int64", (x & 0xFFFFFFFF) | (y << 32), "Ptr*", &p := 0)   ; IUIAutomation::ElementFromPoint
    if !p
        return ""
    el := ComValue(13, p)           ; releases the element when it goes out of scope
    ComCall(21, el, "Int*", &type := 0)                                     ; get_CurrentControlType
    ComCall(43, el, "Ptr", rc := Buffer(16))                                ; get_CurrentBoundingRectangle
    return {el: el, type: type, l: NumGet(rc, 0, "Int"), t: NumGet(rc, 4, "Int"), r: NumGet(rc, 8, "Int"), b: NumGet(rc, 12, "Int")}
}

; The direct children of an element as [{type, l, t, r, b}], fetched in one round trip.
ChildrenOf(el) {
    static all := "", cache := ""
    if !IsObject(cache) {
        ComCall(21, UIA, "Ptr*", &p := 0), all := ComValue(13, p)        ; CreateTrueCondition
        ComCall(20, UIA, "Ptr*", &p := 0), cache := ComValue(13, p)      ; CreateCacheRequest
        ComCall(3, cache, "Int", 30003)                                     ; AddProperty ControlType
        ComCall(3, cache, "Int", 30001)                                     ; AddProperty BoundingRectangle
    }
    out := []
    ComCall(8, el, "Int", 2, "Ptr", all, "Ptr", cache, "Ptr*", &p := 0)    ; FindAllBuildCache, children
    if !p
        return out
    arr := ComValue(13, p)
    ComCall(3, arr, "Int*", &n := 0)                                        ; get_Length
    Loop Min(n, 100) {
        ComCall(4, arr, "Int", A_Index - 1, "Ptr*", &p := 0)               ; GetElement
        c := ComValue(13, p)
        ComCall(53, c, "Int*", &type := 0)                                  ; get_CachedControlType
        ComCall(75, c, "Ptr", rc := Buffer(16))                             ; get_CachedBoundingRectangle
        out.Push({type: type, l: NumGet(rc, 0, "Int"), t: NumGet(rc, 4, "Int"), r: NumGet(rc, 8, "Int"), b: NumGet(rc, 12, "Int")})
    }
    return out
}
