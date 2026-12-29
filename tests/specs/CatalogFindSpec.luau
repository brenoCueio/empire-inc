--!strict
-- Busca inteligente e filtros do Construir (seções 14 e 15 da diretriz).
local Catalog = require("../../src/shared/Config/Catalog")
local Tags = require("../../src/shared/Config/CatalogTags")
local Words = require("../../src/shared/Config/SearchWords")
local Find = require("../../src/shared/Logic/CatalogFind")
local Index = require("../../src/shared/Logic/CatalogIndex")
local Strings = require("../../src/shared/Localization/Strings")

return function(t: any)
	local index = Index.new(Catalog.all(), Tags)
	local finder = Find.new(
		Index.docs(index, function(key, locale)
			return Strings.get(key, locale)
		end),
		Words
	)
	local function has(query: string, ...: string)
		local ids = Find.find(finder, query)
		for _, id in { ... } do
			t.truthy(table.find(ids, id), `"{query}" devia achar {id}`)
		end
		return ids
	end
	local function lacks(query: string, ...: string)
		local ids = Find.find(finder, query)
		for _, id in { ... } do
			t.falsy(table.find(ids, id), `"{query}" não devia achar {id}`)
		end
	end

	t.describe("CatalogFind (busca e filtros)", function()
		t.it("exemplos do Breno", function()
			has("caixa", "checkout", "counter", "self_kiosk", "crate_stack", "atm")
			has("banco", "bench", "atm", "bank_teller", "vault_door")
			has("geladeira", "fridge", "fridge_drinks", "fridge_dairy", "icecream_freezer")
			has("luz", "lamp", "garden_post", "wall_lamp", "led_strip_arch", "ceiling_light")
			has("vidro", "wall_window", "wall_shopfront", "wall_glass", "railing_glass")
			has("carro", "car_showcase", "parking_spot", "car_lift")
			has("plantas", "plant", "flower_bed", "garden_tree", "hedge")
		end)
		t.it("inglês, plural, sem acento, maiúsculas e palavras soltas", function()
			has("fridges", "fridge")
			has("chairs", "chair", "office_chair")
			has("RELÓGIOS", "floor_clock", "street_clock")
			has("fogueira patio", "fire_pit")
			has("fire_pit", "fire_pit")
			has("mesa de centro", "coffee_table")
			has("portões", "parking_gate")
		end)
		t.it("erros de digitação só quando nada bate", function()
			has("geladera", "fridge")
			has("cadiera", "chair")
			has("prateleria", "shelf")
			t.truthy(Find.near("piso", "pisso", 1))
			t.falsy(Find.near("mesa", "piso", 1))
		end)
		t.it("nada de peça fora do assunto, e o mais parecido vem antes", function()
			lacks("porta", "wall_window")
			lacks("sofá", "stove")
			lacks("caixa", "telescope")
			t.eq(#Find.find(finder, "xyzzyq"), 0)
			t.eq(#Find.find(finder, "  "), 0)
			t.eq(#Find.find(finder, "de"), 0)
			local ids = has("cadeira", "chair")
			t.truthy(
				(table.find(ids, "chair") :: number) < (table.find(ids, "bench") or 1e9),
				"cadeira antes de banco"
			)
		end)
		t.it("toda peça é achada pelo próprio nome nos dois idiomas", function()
			for _, item in Catalog.all() do
				for _, locale in { "pt-br", "en" } do
					local name = Strings.get("item." .. item.id, locale)
					t.truthy(
						table.find(Find.find(finder, name), item.id),
						`{item.id} pelo nome "{name}"`
					)
				end
			end
		end)

		local function info(id: string)
			local item = Catalog.get(id) :: any
			local tag = index.tags[id]
			return { item = item, at = tag.at, seg = tag.seg, price = item.price }
		end
		t.it("filtros combinam: negócios somam, o resto precisa bater junto", function()
			local all = index.order
			local three = Find.filter(all, {
				segments = { supermarket = true, cafe = true, restaurant = true },
				traits = { functional = true },
				max = 1500,
				order = "cheap",
			}, info, 0)
			t.truthy(table.find(three, "shelf") and table.find(three, "coffee_machine"))
			t.falsy(table.find(three, "treadmill"), "academia fica fora")
			t.falsy(table.find(three, "stove"), "acima do preço")
			local last = 0
			for _, id in three do
				local x = info(id)
				t.truthy(x.price >= last and x.price <= 1500, id)
				last = x.price
			end
			for _, id in Find.filter(all, { size = "1x2", affordable = true }, info, 500) do
				local x = info(id)
				t.eq(x.item.w * x.item.d, 2, id)
				t.truthy(x.price <= 500, id)
			end
			t.eq(#Find.filter(all, {}, info, 0), #all, "sem filtro mostra tudo")
			t.eq(Find.active({ order = "cheap", segments = { bank = true, cafe = false } }), 2)
		end)
	end)
end
