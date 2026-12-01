-- Plasma-style custom tiling zones.
--   Super+A            open the zone editor (draw/split/resize zones, set the gap)
--   Super+drag window  move it as usual; hold Shift while dragging to show the zones,
--                      release over one to snap the window to that zone
--   Super+Alt+1..9     snap the focused window to zone N
-- The layout is written by ~/.local/bin/hypr-zones to ~/.config/hypr/zones/zones.txt and is
-- re-read on every snap, so editor changes apply instantly (no reload needed).

local HOME = os.getenv("HOME")
local FLAT = HOME .. "/.config/hypr/zones/zones.txt"
local BIN = HOME .. "/.local/bin/hypr-zones"
local FLAG = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/hypr-zones.show"

-- The overlay daemon shows the zones while FLAG exists (no process spawn per frame).
local function overlay(on)
    if on then
        local f = io.open(FLAG, "w")
        if f then f:close() end
    else
        os.remove(FLAG)
    end
end

local function read_zones()
    local gap, zones = 12, {}
    local f = io.open(FLAT, "r")
    if not f then return gap, zones end
    for line in f:lines() do
        local g = line:match("^gap%s+(%d+)")
        if g then gap = tonumber(g) end
        local x, y, w, h = line:match("^zone%s+([%d.]+)%s+([%d.]+)%s+([%d.]+)%s+([%d.]+)")
        if x then zones[#zones + 1] = { tonumber(x), tonumber(y), tonumber(w), tonumber(h) } end
    end
    f:close()
    return gap, zones
end

-- Same maths as hypr-zones zone_px(): usable area minus the bar, outer gap = inner gap = gap.
local function zone_rect(mon, gap, z)
    local r = mon.reserved
    local sc = mon.scale or 1
    local ux, uy = mon.x + r.left + gap / 2, mon.y + r.top + gap / 2
    local uw = mon.width / sc - r.left - r.right - gap
    local uh = mon.height / sc - r.top - r.bottom - gap
    return ux + z[1] * uw + gap / 2, uy + z[2] * uh + gap / 2, z[3] * uw - gap, z[4] * uh - gap
end

local function place(w, x, y, ww, hh)
    -- Hyprland draws the border outside the window, so pull the window in by the border width.
    local b = tonumber(hl.get_config("general:border_size")) or 2
    if w.fullscreen and w.fullscreen ~= 0 then
        hl.dispatch(hl.dsp.focus({ window = w }))
        hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0 }))
    end
    if not w.floating then
        hl.dispatch(hl.dsp.window.float({ window = w, action = "enable" }))
    end
    hl.dispatch(hl.dsp.window.resize({ window = w, x = math.floor(ww - 2 * b), y = math.floor(hh - 2 * b) }))
    hl.dispatch(hl.dsp.window.move({ window = w, x = math.floor(x + b), y = math.floor(y + b) }))
end

local function snap_to_index(w, mon, idx)
    local gap, zones = read_zones()
    local z = zones[idx]
    if not (w and mon and z) then return end
    place(w, zone_rect(mon, gap, z))
end

local function zone_at_cursor(mon)
    local gap, zones = read_zones()
    local p = hl.get_cursor_pos()
    if not (p and mon) then return nil end
    for i, z in ipairs(zones) do
        local x, y, w, h = zone_rect(mon, gap, z)
        if p.x >= x - 6 and p.x <= x + w + 6 and p.y >= y - 6 and p.y <= y + h + 6 then return i end
    end
    return nil
end

local function shift_down()
    return hl.is_key_down("Shift_L") or hl.is_key_down("Shift_R")
end

---- drag tracking -------------------------------------------------------
local drag = nil -- { addr, shift, shown }

local poll = hl.timer(function()
    if not drag then return end
    local s = shift_down()
    if s then drag.shift = true end
    if s and not drag.shown then
        drag.shown = true
        overlay(true)
    elseif not s and drag.shown then
        drag.shown = false
        drag.shift = false -- Plasma behaviour: letting go of Shift before dropping cancels the snap
        overlay(false)
    end
end, { timeout = 25, type = "repeat" })
poll:set_enabled(false)

-- Press: remember which window is being dragged (non-consuming, so the native drag still runs).
hl.bind("SUPER + mouse:272", function()
    local w = hl.get_active_window()
    if not w then return end
    drag = { addr = w.address, shift = shift_down(), shown = false }
    poll:set_enabled(true)
end, { non_consuming = true })

-- Native drag (moved here from keybinds.lua so the tracker above is registered first).
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })

-- Release: if Shift is held over a zone, snap the dragged window into it.
hl.bind("mouse:272", function()
    if not drag then return end
    local d = drag
    drag = nil
    poll:set_enabled(false)
    if d.shown then overlay(false) end
    if not (d.shift and shift_down()) then return end
    -- run just after Hyprland finishes its own drop
    hl.timer(function()
        local mon = hl.get_monitor_at_cursor()
        local idx = zone_at_cursor(mon)
        local w = hl.get_window("address:" .. d.addr)
        if idx and w then snap_to_index(w, mon, idx) end
    end, { timeout = 40, type = "oneshot" })
end, { release = true, ignore_mods = true, non_consuming = true })

---- keyboard -------------------------------------------------------------
hl.bind("SUPER + A", hl.dsp.exec_cmd(BIN .. " edit"))
for i = 1, 9 do
    hl.bind("SUPER + ALT + " .. i, function()
        snap_to_index(hl.get_active_window(), hl.get_active_monitor(), i)
    end)
end

---- overlay surface ------------------------------------------------------
hl.layer_rule({ name = "hypr-zones", match = { namespace = "^hypr-zones$" }, no_anim = true })
hl.exec_cmd(BIN .. " daemon") -- no-op if one is already running
