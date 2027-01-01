--[[
	Panel: o X fecha pelo lugar do clique quando algo invisível o cobre, e
	não fecha quando o jogador clicou numa peça visível por cima dele.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local function loadPanel()
	local env = setmetatable({
		script = { Parent = { Parent = {} } },
		game = {
			GetService = function()
				return {}
			end,
		},
		TweenInfo = { new = function() end },
		Enum = { EasingStyle = {}, EasingDirection = {} },
		require = function()
			return {}
		end,
	}, { __index = _G })
	return luau.load(
		fs.readFile("src/client/UI/Panel.luau"),
		{ debugName = "Panel", environment = env }
	)()
end

local function object(parent: any, transparency: number): any
	return {
		BackgroundTransparency = transparency,
		IsDescendantOf = function(_, other)
			local at = parent
			while at do
				if at == other then
					return true
				end
				at = at.parent
			end
			return false
		end,
		parent = parent,
	}
end

return function(t)
	t.describe("Painel: clique no X", function()
		local Panel = loadPanel()
		local gui, other = {}, {}
		local close = object(gui, 0)
		t.it("fecha com o X por cima ou coberto por peça invisível de outra tela", function()
			t.truthy(Panel.hits(close, gui, { close }))
			t.truthy(Panel.hits(close, gui, { object(other, 1), object(other, 1), close }))
			t.truthy(Panel.hits(close, gui, { object(close, 1), close }))
		end)
		t.it("não fecha fora do X nem com peça visível ou camada do painel por cima", function()
			t.falsy(Panel.hits(close, gui, {}))
			t.falsy(Panel.hits(close, gui, { object(gui, 0) }))
			t.falsy(Panel.hits(close, gui, { object(other, 0), close }))
			t.falsy(Panel.hits(close, gui, { object(gui, 1), close }))
		end)
	end)
end
