-- Compass: a heading strip on the HUD, under the time controls.
--
-- World axes (assumed, and matching the game's own code): +X is East, -Y is
-- North, so +Y is South.
--   CommonLua/Libs/Camp/Buildings/Building.lua: forward_dir 0 = East,
--     90*60 = South (+y), 180*60 = West, 270*60 = North (-y)
--   CommonLua/Libs/Camp/Construction/ConstructCeiling.lua: north = y - half voxel
-- CalcOrientation(p1, p2) returns the XY angle of p1 -> p2 in arc-minutes in
-- that convention (0 = +X), so the camera's compass bearing (0 = N, 90 = E) is
-- orientation + 90 deg.
--
-- The HUD is the InGameInterface dialog (Lua/XTemplates/InGameInterface.lua);
-- its idTopLeft column (a VList) holds HUDTimeControls, and the strip is added
-- after it. The dialog is the IdNode, so it is igi.idTopLeft, not
-- igi.idContent.idTopLeft.
--
-- The mod sandbox has no math library and errors on undefined globals, so
-- engine globals are read with rawget and arithmetic stays in integers
-- (MulDivRound).
--
-- Cost (CommonLua/X/XWindow.lua):
--   * Idle: one camera.GetYaw() call per tick (an int, no allocation). The
--     heading is only recomputed when the yaw changes.
--   * Turning: the marks are Dock = "ignore" children placed with SetBox, which
--     only invalidates drawing. (SetMargins would invalidate layout, re-laying
--     out every ancestor up to the desktop each frame.) A mark is only touched
--     when its pixel position or visibility changes.
--   * Drawing: the compass is an XDrawCache, so while it doesn't change its
--     draw commands are replayed rather than rebuilt.
--   * GetCamera() is avoided: in the RTS camera it also builds a properties
--     table on every call.

local Compass = rawget(_G, "Compass")
if not Compass then Compass = {}; rawset(_G, "Compass", Compass) end

Compass.Version = "0.2.0"

Compass.Config = Compass.Config or {
	width = 276,          -- strip width (UI units): the base of the time panel
	height = 24,
	edge_inset = 10,      -- +-90 deg lands this far inside the edges, so facing
	                      -- North, W and E are just visible
	tick_step = 15,       -- degrees between minor ticks
	tick_ms = 33,         -- real-time poll period (only GetYaw when idle)
}

local function global(name)
	local ok, v = pcall(rawget, _G, name)
	if ok then return v end
end

local LABELS = {
	[0] = "N", [45] = "NE", [90] = "E", [135] = "SE",
	[180] = "S", [225] = "SW", [270] = "W", [315] = "NW",
}

local MIN_PER_DEG = 60

-- Text styles from items.lua (HUD colours and shadow, LibelSuitRg 16 and 14).
-- If they failed to load, fall back to the HUD clock's style.
local function style(id)
	local styles = global("TextStyles")
	if type(styles) == "table" and styles[id] then return id end
	return "HUDTime"
end
local FULL = 360 * MIN_PER_DEG
local HALF = 180 * MIN_PER_DEG  -- integers only: "/" would give a float

-- Engine functions, looked up once.
local camera = global("camera")
local cam_yaw = camera and camera.GetYaw
local cam_dir = camera and camera.GetDirection
local calc_orientation = global("CalcOrientation")
local point30 = global("point30") or point(0, 0, 0)

-- Camera bearing in arc-minutes: 0 = North, 90*60 = East. nil if unknown
-- (no camera, or looking straight down).
function Compass.heading()
	if not cam_dir or not calc_orientation then return end
	local dir = cam_dir()
	if not dir or (dir:x() == 0 and dir:y() == 0) then return end
	return (calc_orientation(point30, dir) + 90 * MIN_PER_DEG) % FULL
end

-- Signed difference b - h in arc-minutes, in [-180, 180) degrees.
local function delta(b, h)
	return (b - h + FULL + HALF) % FULL - HALF
end

---------------------------------------------------------------- the widget

local function new(class, props, parent)
	local cls = global(class)
	if type(cls) ~= "table" then return end
	local ok, win = pcall(cls.new, cls, props, parent)
	if ok then return win end
end

local function is_open(win)
	-- XWindow states: "new" (before Open), "open", "closing", "destroying"
	return win and (win.window_state == "open" or win.window_state == "new")
end

function Compass.build(parent)
	local cfg = Compass.Config
	local W, H = cfg.width, cfg.height
	local root = new("XDrawCache", {
		Id = "idCompass",
		HAlign = "left",
		VAlign = "top",
		Margins = box(0, 0, 0, 0),  -- flush with the screen edge and the time panel
		LayoutMethod = "VList",
		HandleMouse = false,
	}, parent)
	if not root then return end

	local strip = new("XWindow", {
		Id = "idCompassStrip",
		MinWidth = W, MaxWidth = W,
		MinHeight = H, MaxHeight = H,
		Background = RGBA(0, 0, 0, 140),
		BorderWidth = 1,
		BorderColor = RGBA(255, 255, 255, 60),
		Clip = "self",
		HandleMouse = false,
	}, root)

	local marks = {}
	for b = 0, 359, cfg.tick_step do
		local label = LABELS[b]
		local cardinal = b % 90 == 0
		local tick_h = label and 6 or 4
		local tick = new("XWindow", {
			Dock = "ignore",
			Background = RGBA(255, 255, 255, label and 220 or 120),
			HandleMouse = false,
		}, strip)
		local text = label and new("XText", {
			Dock = "ignore",
			Padding = box(0, 0, 0, 0),
			TextHAlign = "center",
			TextStyle = style(cardinal and "CompassCardinal" or "CompassMinor"),
			Translate = false,
			HandleMouse = false,
		}, strip)
		if text then
			text:SetText(label)
			if b == 0 then pcall(text.SetTextColor, text, RGB(235, 90, 70)) end
		end
		marks[#marks + 1] = { bearing = b * MIN_PER_DEG, tick = tick, tick_h = tick_h, text = text }
	end

	-- Fixed centre pointer (the direction the camera faces), drawn last so it
	-- sits on top of the marks.
	new("XWindow", {
		HAlign = "center", VAlign = "top",
		MinWidth = 2, MaxWidth = 2,
		MinHeight = H, MaxHeight = H,
		Background = RGBA(255, 210, 90, 230),
		HandleMouse = false,
	}, strip)

	Compass.ui = { root = root, strip = strip, marks = marks, heading = false, yaw = false }
	-- The strip's layout (open, UI scale or resolution change) moves or resizes
	-- it: place the marks again then.
	strip.OnLayoutComplete = function(self)
		pcall(Compass.place, true)
	end
	return root
end

-- Put the marks where heading h puts them. Ignored-dock children are not laid
-- out by the strip, so this sets their boxes (screen pixels) directly.
function Compass.place(force)
	local ui = Compass.ui
	if not ui or not is_open(ui.root) then return end
	local h = ui.heading
	if not h then
		h = Compass.heading()
		if not h then return end
		ui.heading = h
	end
	local strip = ui.strip
	local cb = strip.content_box
	local left, top, right, bottom = cb:minx(), cb:miny(), cb:maxx(), cb:maxy()
	local w = right - left
	if w <= 0 then return end
	local scale = strip.scale
	local half_w = MulDivRound(w, 1, 2)
	local inset = ScaleXY(scale, Compass.Config.edge_inset, 0)
	local reach = half_w - inset                  -- px from the centre to +-90 deg
	local half_view = MulDivRound(half_w, 90 * MIN_PER_DEG, reach) + 20 * MIN_PER_DEG
	local tick_w = ScaleXY(scale, 2, 0)
	local text_w = ScaleXY(scale, 40, 0)
	local cx = left + half_w
	for _, m in ipairs(ui.marks) do
		local d = delta(m.bearing, h)
		local visible = d >= -half_view and d <= half_view
		local x = cx + MulDivRound(d, reach, 90 * MIN_PER_DEG)
		if force or visible ~= m.visible or (visible and x ~= m.x) then
			m.visible, m.x = visible, x
			if m.tick then
				m.tick:SetVisible(visible)
				if visible then
					local _, th = ScaleXY(scale, 0, m.tick_h)
					m.tick:SetBox(x - MulDivRound(tick_w, 1, 2), bottom - th, tick_w, th)
				end
			end
			if m.text then
				m.text:SetVisible(visible)
				if visible then m.text:SetBox(x - MulDivRound(text_w, 1, 2), top, text_w, bottom - top) end
			end
		end
	end
end

-- Poll: cheap when the camera hasn't turned.
function Compass.update()
	local ui = Compass.ui
	if not ui or not cam_yaw then return end
	local yaw = cam_yaw()
	if yaw == ui.yaw then return end
	ui.yaw = yaw
	if not is_open(ui.root) then return end
	local h = Compass.heading()
	if not h or h == ui.heading then return end
	ui.heading = h
	Compass.place()
end

-- Add the strip to the HUD (once per InGameInterface).
function Compass.attach(igi)
	igi = igi or (global("GetInGameInterface") and global("GetInGameInterface")())
	if not igi then return end
	local ok, top_left = pcall(function() return igi.idTopLeft end)
	local parent = ok and top_left or igi
	if Compass.ui and is_open(Compass.ui.root) and Compass.ui.root.parent == parent then return end
	if Compass.ui and is_open(Compass.ui.root) then pcall(Compass.ui.root.Close, Compass.ui.root) end
	Compass.ui = nil
	local root = Compass.build(parent)
	if root then pcall(root.Open, root) end
end

function Compass.Start()
	if Compass.running then return end
	local create, sleep = global("CreateRealTimeThread"), global("Sleep")
	if type(create) ~= "function" or type(sleep) ~= "function" then return end
	Compass.running = true
	create(function()
		while Compass.running do
			local ok, err = pcall(Compass.update)
			if not ok then print("[Compass] " .. tostring(err)) end
			sleep(Compass.Config.tick_ms)
		end
	end)
end

local function on_msg(name, fn)
	local OnMsg = global("OnMsg")
	if type(OnMsg) == "table" then pcall(function() OnMsg[name] = fn end) end
end

on_msg("InGameInterfaceCreated", function(igi) pcall(Compass.attach, igi) end)

pcall(Compass.attach)   -- mod enabled with a game already running
Compass.Start()
