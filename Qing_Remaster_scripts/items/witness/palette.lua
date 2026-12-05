-- Shared Witness color / spritesheet palette (familiar + completed path).

local palette = {}

-- Path RGB matches player-facing stroke; texture is ANM2 sheet 0 replacement.
palette.ENTRIES = {
	{
		id = 1,
		key = "cyan",
		texture = "gfx/mimics/Witness/Witness.png",
		path = { r = 88 / 255, g = 223 / 255, b = 220 / 255 }, -- #58DFDC
	},
	{
		id = 2,
		key = "yellow",
		texture = "gfx/mimics/Witness/Witness_Yellow.png",
		path = { r = 243 / 255, g = 227 / 255, b = 106 / 255 }, -- #F3E36A
	},
	{
		id = 3,
		key = "orange",
		texture = "gfx/mimics/Witness/Witness_Orange.png",
		path = { r = 255 / 255, g = 179 / 255, b = 107 / 255 }, -- #FFB36B
	},
	{
		id = 4,
		key = "purple",
		texture = "gfx/mimics/Witness/Witness_Purple.png",
		path = { r = 215 / 255, g = 155 / 255, b = 255 / 255 }, -- #D79BFF
	},
	{
		id = 5,
		key = "green",
		texture = "gfx/mimics/Witness/Witness_Green.png",
		path = { r = 142 / 255, g = 234 / 255, b = 139 / 255 }, -- #8EEA8B
	},
	{
		id = 6,
		key = "pink",
		texture = "gfx/mimics/Witness/Witness_Pink.png",
		path = { r = 239 / 255, g = 141 / 255, b = 171 / 255 }, -- #EF8DAB
	},
}

palette.WHITE = { r = 1, g = 1, b = 1 }

function palette.get(id)
	local n = #palette.ENTRIES
	if not id or id < 1 then id = 1 end
	id = ((id - 1) % n) + 1
	return palette.ENTRIES[id]
end

function palette.path_color(id)
	return palette.get(id).path
end

function palette.texture(id)
	return palette.get(id).texture
end

return palette
