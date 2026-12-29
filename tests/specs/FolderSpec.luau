local AccessNeeds = require("../../src/shared/Config/AccessNeeds")
local Catalog = require("../../src/shared/Config/Catalog")
local CatalogIndex = require("../../src/shared/Logic/CatalogIndex")
local CatalogTags = require("../../src/shared/Config/CatalogTags")
local FolderLogic = require("../../src/shared/Logic/FolderLogic")
local ItemFacts = require("../../src/shared/Logic/ItemFacts")
local Strings = require("../../src/shared/Localization/Strings")

return function(t)
	t.describe("Pastas de favoritos", function()
		t.it("nome: limpa espaços e recusa vazio, longo e controle", function()
			t.eq(FolderLogic.clean("  Minha   loja "), "Minha loja")
			t.eq(select(2, FolderLogic.clean("   ")), "length")
			t.eq(select(2, FolderLogic.clean(string.rep("a", 25))), "length")
			t.eq(select(2, FolderLogic.clean("a\nb")), "invalid")
			t.eq(select(2, FolderLogic.clean(3)), "invalid")
		end)
		t.it("cria, renomeia e apaga; nome não repete", function()
			local f = {}
			t.eq(FolderLogic.save(f, nil, "Loja"), nil)
			t.eq(FolderLogic.save(f, nil, "loja"), "taken")
			t.eq(FolderLogic.save(f, "Loja", "LOJA"), nil)
			t.eq(f[1].n, "LOJA")
			t.eq(FolderLogic.save(f, "sumiu", "x"), "missing")
			t.truthy(FolderLogic.remove(f, "LOJA"))
			t.eq(FolderLogic.remove(f, "LOJA"), false)
			for n = 1, FolderLogic.MAX do
				t.eq(FolderLogic.save(f, nil, `P{n}`), nil)
			end
			t.eq(FolderLogic.save(f, nil, "mais uma"), "full")
			t.truthy(FolderLogic.isValid(f))
		end)
		t.it("peças: liga, desliga e respeita o limite", function()
			local f = { { n = "A", i = {} } }
			t.eq(FolderLogic.toggle(f, "A", "wall"), nil)
			t.eq(f[1].i.wall, true)
			t.eq(FolderLogic.toggle(f, "A", "wall"), nil)
			t.eq(f[1].i.wall, nil)
			t.eq(FolderLogic.toggle(f, "B", "wall"), "missing")
			for n = 1, FolderLogic.ITEMS_MAX do
				FolderLogic.toggle(f, "A", `i{n}`)
			end
			t.eq(FolderLogic.toggle(f, "A", "wall"), "itemsFull")
			t.truthy(FolderLogic.isValid(f))
			f[1].i.wall = true
			t.eq(FolderLogic.isValid(f), false)
		end)
		t.it("perfil: recusa formato estranho", function()
			t.eq(FolderLogic.isValid("x"), false)
			t.eq(FolderLogic.isValid({ a = { n = "A", i = {} } }), false)
			t.eq(FolderLogic.isValid({ { n = "A", i = {} }, { n = "a", i = {} } }), false)
			t.eq(FolderLogic.isValid({ { n = "A", i = { wall = 1 } } }), false)
		end)
	end)

	t.describe("Ficha da peça", function()
		t.it("todo fato de toda peça tem texto nas duas línguas", function()
			local index = CatalogIndex.new(Catalog.all(), CatalogTags)
			for _, item in Catalog.all() do
				local tags = index.tags[item.id]
				for _, fact in ItemFacts.of(item, tags.at, tags.seg, 2) do
					for locale, texts in Strings.TABLES do
						t.truthy(texts[fact.key], `{locale}: falta {fact.key} ({item.id})`)
					end
				end
			end
		end)
		t.it("mostra as propriedades que o servidor usa", function()
			local function has(id, key)
				for _, fact in ItemFacts.of(Catalog.get(id), {}, {}, 1) do
					if fact.key == "cat.fact." .. key then
						return fact.params or true
					end
				end
				return nil
			end
			t.eq(has("shelf_wide", "units").n, 96)
			t.eq(has("shelf_wide", "sections").n, 2)
			t.eq(has("pallet_rack", "boxes").n, 24)
			t.truthy(has("griddle", "station"))
			t.truthy(has("checkout", "access.back.staff"))
			t.eq(has("wall", "units"), nil)
			t.eq(has("wall", "models"), nil)
			t.truthy(AccessNeeds.ITEMS.checkout)
		end)
	end)
end
