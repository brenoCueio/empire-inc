--!strict
local NpcStyle = require("../../src/shared/Logic/NpcStyle")

return function(t: any)
	t.describe("NpcStyle (aparência dos clientes)", function()
		t.it("mesma semente, mesmo visual; sementes diferentes variam", function()
			local a, b = NpcStyle.pick(42), NpcStyle.pick(42)
			t.eq(a.shirt, b.shirt)
			t.eq(a.hairStyle, b.hairStyle)
			local shirts, hats, styles, bags = {}, {}, {}, 0
			local kids, seniors, glasses = 0, 0, 0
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
				if s.age == "kid" then
					kids += 1
					t.truthy(s.height >= 0.72 and s.height <= 0.8)
					t.falsy(s.bag)
				elseif s.age == "senior" then
					seniors += 1
					t.truthy(s.height >= 0.92 and s.height <= 0.98)
				else
					t.truthy(s.height >= 0.9 and s.height <= 1.1)
				end
				if s.glasses then
					glasses += 1
				end
			end
			local n = 0
			for _ in shirts do
				n += 1
			end
			t.truthy(n >= 8, `só {n} cores de camisa`)
			t.truthy(hats[0] and hats[1] and hats[2], "todos os chapéus aparecem")
			t.truthy(styles[0] and styles[3], "todos os cabelos aparecem")
			t.truthy(bags > 40 and bags < 180, tostring(bags))
			-- Acabamento de personagens: crianças, mais velhos e óculos aparecem.
			t.truthy(kids >= 15 and kids <= 50, `crianças {kids}`)
			t.truthy(seniors >= 18 and seniors <= 60, `mais velhos {seniors}`)
			t.truthy(glasses >= 40 and glasses <= 110, `óculos {glasses}`)
		end)
	end)
end
