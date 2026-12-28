--!strict
local NpcStyle = require("../../src/shared/Logic/NpcStyle")

return function(t: any)
	t.describe("NpcStyle (aparência dos clientes)", function()
		t.it("mesma semente, mesmo visual; sementes diferentes variam", function()
			local a, b = NpcStyle.pick(42), NpcStyle.pick(42)
			t.eq(a.shirt, b.shirt)
			t.eq(a.hairStyle, b.hairStyle)
			local shirts, hats, styles, bags = {}, {}, {}, 0
			for seed = 1, 300 do
				local s = NpcStyle.pick(seed)
				shirts[s.shirt] = true
				hats[s.hat] = true
				styles[s.hairStyle] = true
				if s.bag then
					bags += 1
				end
				t.truthy(
					s.pants ~= s.shirt or s.shirt == NpcStyle.CLOTHES[6],
					"calça igual à camisa"
				)
				t.truthy(s.height >= 0.9 and s.height <= 1.1)
			end
			local n = 0
			for _ in shirts do
				n += 1
			end
			t.truthy(n >= 8, `só {n} cores de camisa`)
			t.truthy(hats[0] and hats[1] and hats[2], "todos os chapéus aparecem")
			t.truthy(styles[0] and styles[3], "todos os cabelos aparecem")
			t.truthy(bags > 40 and bags < 180, tostring(bags))
		end)
	end)
end
