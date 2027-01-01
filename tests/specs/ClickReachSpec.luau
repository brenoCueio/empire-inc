--[[
	ClickReach: o botão de fechar responde pelo lugar do clique quando algo
	invisível de outra tela o cobre, e nunca quando o clique era para outra peça.
]]
local ClickReach = require("../../src/shared/Logic/ClickReach")

local function object(parent: any, transparency: number): any
	local self
	self = {
		parent = parent,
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
		FindFirstAncestorWhichIsA = function()
			local at = self
			while at.parent do
				at = at.parent
			end
			return at
		end,
	}
	return self
end

return function(t)
	t.describe("Clique no botão de fechar", function()
		local gui, other = {}, {}
		local close = object(gui, 0)
		local buttons = { [close] = true, [object(other, 0)] = true }
		t.it("acha o botão, mesmo coberto por peça invisível de outra tela", function()
			t.eq(ClickReach.find({ close }, buttons), close)
			t.eq(ClickReach.find({ object(other, 1), object(other, 1), close }, buttons), close)
			t.eq(ClickReach.find({ object(close, 1), close }, buttons), close)
		end)
		t.it("não age fora do botão nem com peça visível ou camada da mesma tela", function()
			t.eq(ClickReach.find({}, buttons), nil)
			t.eq(ClickReach.find({ object(gui, 0) }, buttons), nil)
			t.eq(ClickReach.find({ object(other, 0), close }, buttons), nil)
			t.eq(ClickReach.find({ object(gui, 1), close }, buttons), nil)
		end)
	end)
end
