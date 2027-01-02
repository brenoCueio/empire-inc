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
		t.it("aviso por cima não tira o clique do botão", function()
			local toast = object(other, 0)
			toast.Interactable = false
			t.eq(ClickReach.find({ toast, close }, buttons), close)
		end)
		t.it("não age fora do botão nem com peça visível ou camada da mesma tela", function()
			t.eq(ClickReach.find({}, buttons), nil)
			t.eq(ClickReach.find({ object(gui, 0) }, buttons), nil)
			t.eq(ClickReach.find({ object(other, 0), close }, buttons), nil)
			t.eq(ClickReach.find({ object(gui, 1), close }, buttons), nil)
		end)
		t.it("clique no fundo ao lado do botão conta só até a folga", function()
			local function part(parent: any, class: string, x: number, visible: boolean): any
				local p = object(parent, 0)
				p.Parent, p.Visible = parent, visible
				p.AbsolutePosition, p.AbsoluteSize = { X = x, Y = 10 }, { X = 100, Y = 44 }
				p.IsA = function(_, name)
					return name == class or name == "GuiObject"
				end
				return p
			end
			local back = part({}, "Frame", 0, true)
			local x = part(back, "TextButton", 200, true)
			local hidden = part(back, "TextButton", 320, false)
			local own = { [x] = true, [hidden] = true }
			t.eq(ClickReach.near(250, 64, { back }, own), x)
			t.eq(ClickReach.near(190, 30, { back }, own), x)
			t.eq(ClickReach.near(250, 90, { back }, own), nil)
			t.eq(ClickReach.near(330, 30, { back }, own), nil)
			-- Botão de uma linha rolada para fora da lista: não conta.
			local list = part(back, "ScrollingFrame", 0, true)
			list.ClipsDescendants = true
			local rolled = part(list, "TextButton", 110, true)
			t.eq(ClickReach.near(105, 30, { back }, { [rolled] = true }), nil)
			t.eq(ClickReach.near(99, 30, { back }, { [rolled] = true }), rolled)
			t.eq(ClickReach.near(190, 30, { part(back, "TextButton", 90, true), back }, own), nil)
		end)
	end)
end
