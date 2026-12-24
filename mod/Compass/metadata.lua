return PlaceObj('ModDef', {
	'title', "Compass",
	'description', "Adds a compass strip to the HUD, under the time controls. It shows which way the camera faces: N, NE, E, SE, S, SW, W and NW slide past a fixed marker as you rotate the view.\n\nNorth is the map's -Y direction and East is +X, the same convention the game's own building code uses.\n\nSafe to add to or remove from an existing save. Works on its own; no other mods needed.",
	'image', "Mod/Compass/Images/Preview.jpg",
	'last_changes', "v0.2: Lighter on the CPU: idle costs one camera call per frame, and turning moves the marks without re-laying out the HUD.",
	'id', "Compass",
	'author', "VenomsLust",
	'version_minor', 2,
	'version', 1,
	'lua_revision', 233360,
	'saved_with_revision', 373414,
	'code', {
		"Code/Compass.lua",
	},
	'has_options', false,
	'TagInterface', true,
})
