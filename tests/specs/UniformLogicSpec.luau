--!strict
local UniformLogic = require("../../src/shared/Logic/UniformLogic")

return function(t: any)
	t.describe("UniformLogic (uniformes por função)", function()
		t.it("padrão por função, validação e perfil", function()
			local spec = UniformLogic.get(nil, "cashier")
			t.eq(spec.p, "vest")
			t.truthy(UniformLogic.validate("cashier", "apron", 3, false))
			t.falsy(UniformLogic.validate("cashier", "cape", 3, false))
			t.falsy(UniformLogic.validate("cashier", "apron", 0, false))
			t.falsy(UniformLogic.validate("cashier", "apron", 1.5, false))
			t.falsy(UniformLogic.validate("cashier", "apron", #UniformLogic.COLORS + 1, false))
			t.falsy(UniformLogic.validate("boss", "apron", 1, false))
			t.falsy(UniformLogic.validate("cashier", "apron", 1, "sim"))
			t.truthy(UniformLogic.isValid(nil))
			t.truthy(UniformLogic.isValid({ cleaner = { p = "shirt", c = 2, h = true } }))
			t.falsy(UniformLogic.isValid({ cleaner = { p = "shirt", c = 99, h = true } }))
			-- Salvo inválido (versão antiga, edição manual) volta ao padrão.
			t.eq(
				UniformLogic.get({ cashier = { p = "x", c = 1, h = true } } :: any, "cashier").p,
				"vest"
			)
		end)

		t.it("cada função tem símbolo de forma própria no crachá, além da cor", function()
			local seen = {}
			for role in UniformLogic.SYMBOLS do
				local spec = UniformLogic.get(nil, role)
				local parts = UniformLogic.parts(spec, role)
				local sig = {}
				local badge = false
				for _, p in parts do
					if p.name == "UniSymbol" then
						table.insert(sig, `{p.shape or "Block"}:{p.angle or 0}`)
					elseif p.name == "UniBadge" then
						badge = true
					end
				end
				t.truthy(badge, `{role} sem crachá`)
				local key = table.concat(sig, ",")
				t.truthy(#sig > 0, `{role} sem símbolo`)
				t.falsy(seen[key], `{role} repete o símbolo de {seen[key]}`)
				seen[key] = role
			end
		end)

		t.it("peça muda o desenho; boné só quando pedido", function()
			local names = {}
			for _, piece in UniformLogic.PIECES do
				local list = {}
				for _, p in UniformLogic.parts({ p = piece, c = 1, h = false }, "stocker") do
					table.insert(list, p.name)
					t.truthy(p.name ~= "UniCap", "boné sem pedir")
				end
				local key = table.concat(list, ",")
				t.falsy(names[key], `{piece} igual a {names[key]}`)
				names[key] = piece
			end
			local capped = 0
			for _, p in UniformLogic.parts({ p = "apron", c = 1, h = true }, "stocker") do
				if p.name == "UniCap" or p.name == "UniBrim" then
					capped += 1
				end
			end
			t.eq(capped, 2)
			-- Macacão pinta pernas da cor; avental fica sobre camisa clara.
			local shirt, legs = UniformLogic.body({ p = "overall", c = 2, h = false })
			t.eq(shirt, legs)
			local s2 = UniformLogic.body({ p = "apron", c = 2, h = false })
			t.truthy(s2[1] > 200, "camisa clara sob o avental")
		end)
	end)
end
