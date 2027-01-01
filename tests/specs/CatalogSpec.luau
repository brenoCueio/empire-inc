local roblox = require("@lune/roblox")
local Build = require("../../src/shared/Config/Build")
local Catalog = require("../../src/shared/Config/Catalog")
local Estate = require("../../src/shared/Config/Estate")
local Strings = require("../../src/shared/Localization/Strings")
local ItemModel = require("../../src/shared/Build/ItemModel")
local DemoStore = require("../../src/shared/Config/DemoStore")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
}

local function countParts(model): number
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

return function(t)
	t.describe("Catalog e ItemModel", function()
		t.it("ids únicos, categorias válidas, nomes nos dois idiomas", function()
			local seen = {}
			local categories = {}
			for _, c in Catalog.CATEGORIES do
				categories[c] = true
				t.truthy(
					Strings.TABLES["pt-br"][`build.cat.{c}`] and Strings.TABLES.en[`build.cat.{c}`],
					c
				)
			end
			for _, item in Catalog.all() do
				t.falsy(seen[item.id], `id repetido {item.id}`)
				seen[item.id] = true
				t.truthy(categories[item.category], `{item.id} categoria`)
				t.truthy(
					item.layer == "floor"
						or item.layer == "object"
						or item.layer == "edge"
						or item.layer == "ceiling",
					`{item.id} layer`
				)
				t.truthy(
					item.price > 0 and math.floor(item.price) == item.price,
					`{item.id} preço`
				)
				t.truthy(
					item.w >= 1 and item.d >= 1 and item.w <= Estate.PARCEL_CELLS,
					`{item.id} tamanho`
				)
				local key = `item.{item.id}`
				t.truthy(Strings.TABLES["pt-br"][key] and Strings.TABLES.en[key], `sem nome: {key}`)
				local desc = `desc.{item.id}`
				t.truthy(
					Strings.TABLES["pt-br"][desc] and Strings.TABLES.en[desc],
					`sem descrição: {desc}`
				)
				t.eq(Catalog.get(item.id), item)
			end
		end)

		t.it(
			"materiais do catálogo e da paleta existem no Roblox e têm nome traduzido",
			function()
				for _, item in Catalog.all() do
					t.truthy(
						pcall(function()
							return (roblox.Enum.Material :: any)[item.material]
						end),
						`{item.id}: {item.material}`
					)
				end
				for _, m in Build.MATERIALS do
					t.truthy(
						Strings.TABLES["pt-br"][`material.{m}`]
							and Strings.TABLES.en[`material.{m}`],
						m
					)
					t.truthy(
						pcall(function()
							return (roblox.Enum.Material :: any)[m]
						end),
						`material {m} existe no Roblox`
					)
				end
			end
		)

		t.it("cor de detalhe muda só pés/moldura, não o corpo (A11)", function()
			local item = Catalog.get("table") :: any
			local base = roblox.CFrame.new(0, 0, 0)
			local plain = ItemModel.build(rbx, item, Estate.CELL, base, { color = { 10, 20, 30 } })
			local accented = ItemModel.build(
				rbx,
				item,
				Estate.CELL,
				base,
				{ color = { 10, 20, 30 }, accent = { 200, 0, 0 } }
			)
			local changed, same = 0, 0
			for _, p in accented:GetDescendants() do
				if p:IsA("BasePart") and p.Name ~= "Root" then
					local q = plain:FindFirstChild(p.Name, true)
					if q and q.Color == p.Color then
						same += 1
					elseif q then
						changed += 1
						t.eq(p.Color, roblox.Color3.fromRGB(200, 0, 0))
					end
				end
			end
			t.truthy(changed > 0, "nenhuma peça de detalhe mudou")
			t.truthy(same > 0, "o corpo também mudou")
		end)

		t.it("V50: pelo menos 50 módulos estruturais (pisos, paredes, circulação)", function()
			local n = #Catalog.byCategory("floors")
				+ #Catalog.byCategory("walls")
				+ #Catalog.byCategory("circulation")
			print(`    módulos estruturais: {n}`)
			t.truthy(n >= 50, `só {n} módulos`)
		end)

		t.it("acabamentos prontos apontam para cor e material válidos, com nome", function()
			local seen = {}
			for _, f in Build.FINISHES do
				t.falsy(seen[f.id], `acabamento repetido {f.id}`)
				seen[f.id] = true
				t.truthy(Build.PALETTE[f.c] ~= nil, `{f.id}: cor {f.c}`)
				t.truthy(Build.MATERIALS[f.m] ~= nil, `{f.id}: material {f.m}`)
				t.truthy(
					Strings.TABLES["pt-br"][`finish.{f.id}`] and Strings.TABLES.en[`finish.{f.id}`],
					f.id
				)
			end
			-- Índices antigos ficam onde estavam (salvos no layout).
			t.eq(Build.MATERIALS[12], "Glass")
			t.eq(#Build.PALETTE >= 32, true)
		end)

		t.it("orçamento de peças: supermercado demo cabe no limite do celular", function()
			-- Régua da fila 17: o demo (191 itens, 2 andares) é a loja pequena de
			-- referência. Medido no celular pela thread do PC; aqui só garantimos
			-- que o número de peças não cresce sem ninguém perceber.
			local total, items = 0, 0
			local worst, worstId = 0, ""
			for _, e in DemoStore.entries() do
				local item = Catalog.get(e.i)
				if item then
					local model =
						ItemModel.build(rbx, item, Estate.CELL, roblox.CFrame.new(0, 0, 0), {
							floors = DemoStore.FLOORS,
							floorHeight = Estate.FLOOR_HEIGHT,
						})
					local n = countParts(model)
					total += n
					items += 1
					if n > worst then
						worst, worstId = n, e.i
					end
				end
			end
			print(`    demo: {items} itens, {total} peças (maior: {worstId} com {worst})`)
			t.truthy(total <= 1200, `demo com {total} peças (régua: 587 em 12/2026)`)
		end)

		t.it("toda luz de item segue a regra da noite (atributo Night)", function()
			-- QA 0k: seta de neon, churrasqueira e ponto de ônibus ficavam acesos de dia.
			-- O WorldService só apaga de dia a luz marcada com Night.
			-- Exceção de propósito: embaixo da laje da garagem é escuro de dia.
			-- Rodada 15:40: luminárias de teto e forro iluminado ficam sob laje.
			local always = {
				garage_light = true,
				ceiling_light = true,
				ceiling_light_linear = true,
				ceiling_grid_light = true,
			}
			local bad = {}
			for _, item in Catalog.all() do
				local model = ItemModel.build(rbx, item, Estate.CELL, roblox.CFrame.new(0, 0, 0), {
					floors = Estate.MAX_FLOORS,
					floorHeight = Estate.FLOOR_HEIGHT,
				})
				for _, d in model:GetDescendants() do
					if
						not always[item.id]
						and (d:IsA("Light") or d:IsA("Fire"))
						and (d:GetAttribute("Night") ~= true or (d :: any).Enabled)
					then
						table.insert(bad, `{item.id}.{d.Parent and d.Parent.Name}.{d.ClassName}`)
					end
				end
			end
			t.eq(table.concat(bad, ", "), "")
		end)

		t.it("detalhes de frente se veem de +Z (frente do jogo)", function()
			-- QA 0k: revisteiro e bebedouro estavam de costas. Regra: um detalhe de
			-- frente (tela, revista, bica, botão...) não pode ficar escondido atrás de
			-- outra peça opaca quando se olha o item de frente (+Z).
			local FRONT = {
				Magazine = true,
				Spout = true,
				Button = true,
				Screen = true,
				Keypad = true,
				Slot = true,
				Marquee = true,
				Glow = true,
			}
			local function box(p: any)
				local c = p.CFrame.Position
				local h = p.Size / 2
				return c.X - h.X, c.X + h.X, c.Y - h.Y, c.Y + h.Y, c.Z - h.Z, c.Z + h.Z
			end
			local bad = {}
			for _, item in Catalog.all() do
				local model = ItemModel.build(rbx, item, Estate.CELL, roblox.CFrame.new(0, 0, 0), {
					floors = Estate.MAX_FLOORS,
					floorHeight = Estate.FLOOR_HEIGHT,
				})
				local parts = {}
				for _, d in model:GetDescendants() do
					if d:IsA("BasePart") and d.Name ~= "Root" then
						table.insert(parts, d)
					end
				end
				for _, f in parts do
					if FRONT[f.Name] then
						local x0, x1, y0, y1, _, z1 = box(f)
						local area = math.max((x1 - x0) * (y1 - y0), 1e-3)
						for _, o in parts do
							if
								o ~= f
								and not FRONT[o.Name]
								and o.Transparency < 0.2
								and o.Material ~= roblox.Enum.Material.Glass
							then
								local a0, a1, b0, b1, c0, _ = box(o)
								local ox = math.max(0, math.min(x1, a1) - math.max(x0, a0))
								local oy = math.max(0, math.min(y1, b1) - math.max(y0, b0))
								if c0 >= z1 - 0.01 and ox * oy > 0.6 * area then
									table.insert(bad, `{item.id}.{f.Name} atrás de {o.Name}`)
									break
								end
							end
						end
					end
				end
			end
			t.eq(table.concat(bad, ", "), "")
		end)

		t.it("todo item vira modelo com Root invisível, peças ancoradas e leves", function()
			for _, item in Catalog.all() do
				local ok, model =
					pcall(ItemModel.build, rbx, item, Estate.CELL, roblox.CFrame.new(0, 0, 0), {
						floors = Estate.MAX_FLOORS,
						floorHeight = Estate.FLOOR_HEIGHT,
					})
				t.truthy(ok, `{item.id}: {model}`)
				if ok then
					t.truthy(model.PrimaryPart, `{item.id} sem PrimaryPart`)
					for _, d in model:GetDescendants() do
						if d:IsA("BasePart") then
							t.truthy(d.Anchored, `{item.id}.{d.Name}`)
						end
					end
					local parts = countParts(model)
					-- Rampa de veículos cobre até 64 células: vale por dezenas de pisos.
					-- 12 delas são as duas barras de altura.
					local most = if item.shape == "ramp" then 90 else 40
					t.truthy(parts <= most, `{item.id} com {parts} peças`)
				end
			end
		end)
		t.it("som em laço só em item que existe e com chave de som em laço", function()
			local Sounds = require("../../src/shared/Config/Sounds")
			for id, key in ItemModel.LOOP_SOUND do
				t.truthy(Catalog.get(id), `{id} não existe`)
				local spec = Sounds.get(key)
				t.truthy(spec and spec.loop, `{key} não é laço`)
			end
		end)

		t.it("decorações animadas: pivô e eixo coerentes, nunca a raiz", function()
			-- O DecorAnimController gira cada peça marcada em volta do pivô
			-- gravado nela; peças do mesmo grupo têm de concordar no pivô.
			local base = roblox.CFrame.new(30, 2, -12) * roblox.CFrame.Angles(0, 0.7, 0)
			local animated = {}
			for _, item in Catalog.all() do
				local model =
					ItemModel.build(rbx, item, Estate.CELL, base, { floors = 1, floorHeight = 12 })
				for _, d in model:GetChildren() do
					if d:IsA("BasePart") and d:HasTag("EmpireSpin") then
						animated[item.id] = true
						t.truthy(d ~= model.PrimaryPart, `{item.id}: raiz animada`)
						local pivot, axis = d:GetAttribute("SpinPivot"), d:GetAttribute("SpinAxis")
						t.eq(typeof(pivot), "Vector3", `{item.id}.{d.Name} pivô`)
						t.eq(typeof(axis), "Vector3", `{item.id}.{d.Name} eixo`)
						t.truthy(
							math.abs(axis.Magnitude - 1) < 1e-3,
							`{item.id}.{d.Name} eixo unitário`
						)
						t.eq(
							type(d:GetAttribute("SpinSpeed")),
							"number",
							`{item.id}.{d.Name} velocidade`
						)
						local mode = d:GetAttribute("SpinMode")
						t.truthy(
							mode == "spin" or mode == "swing" or mode == "orbit" or mode == "slide",
							`{item.id} modo {mode}`
						)
						-- O pivô no mundo fica dentro do volume do item.
						local local3 = base:PointToObjectSpace(d.CFrame:PointToWorldSpace(pivot))
						t.truthy(
							math.abs(local3.X) <= item.w * Estate.CELL / 2 + 0.5,
							`{item.id} pivô fora (X)`
						)
						t.truthy(
							math.abs(local3.Z) <= item.d * Estate.CELL / 2 + 0.5,
							`{item.id} pivô fora (Z)`
						)
					end
				end
			end
			for _, id in
				{ "ferris_wheel", "water_wheel", "pinwheel_garden", "mini_carousel", "swing_set" }
			do
				t.truthy(animated[id], `{id} sem animação`)
			end
		end)
	end)
end
