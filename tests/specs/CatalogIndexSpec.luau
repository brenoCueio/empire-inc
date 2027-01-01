--!strict
-- Navegação do Construir: toda peça tem lugar, nada vazio, variações iguais.
local Catalog = require("../../src/shared/Config/Catalog")
local Tags = require("../../src/shared/Config/CatalogTags")
local Index = require("../../src/shared/Logic/CatalogIndex")
local Strings = require("../../src/shared/Localization/Strings")

return function(t: any)
	local index = Index.new(Catalog.all(), Tags)

	t.describe("CatalogIndex (categorias do Construir)", function()
		t.it("toda peça tem lugar e todo id das etiquetas existe", function()
			for _, item in Catalog.all() do
				t.truthy(#index.tags[item.id].at > 0, `{item.id} sem lugar em CatalogTags.PLACES`)
			end
			local function known(where: string, list: string)
				for id in string.gmatch(list, "%S+") do
					t.truthy(Catalog.get(id), `{where}: {id} não existe no Catalog`)
				end
			end
			for _, place in Tags.PLACES do
				known(place[1], place[2])
			end
			for key, list in Tags.SEGMENTS :: any do
				known(key, list)
			end
			for key, list in Tags.STYLES :: any do
				known(key, list)
			end
		end)

		t.it("caminhos têm três partes, categoria conhecida e nome nos dois idiomas", function()
			for id, tags in index.tags do
				for _, at in tags.at do
					local p = string.split(at, ".")
					t.eq(#p, 3, `{id}: {at}`)
					t.truthy(table.find(Tags.MAIN, p[1]), `{id}: categoria {p[1]}`)
				end
				for _, seg in tags.seg do
					t.truthy((Tags.SEGMENTS :: any)[seg], `{id}: segmento {seg}`)
				end
				for _, style in tags.style do
					t.truthy((Tags.STYLES :: any)[style], `{id}: estilo {style}`)
				end
			end
			for _, label in Index.labels(index) do
				for lang, texts in Strings.TABLES :: any do
					if type(texts) == "table" then
						t.truthy(texts[label], `{label} sem texto em {lang}`)
					end
				end
			end
		end)

		t.it("toda peça é achada descendo os níveis, e nenhum nível é vazio", function()
			local reached: { [string]: boolean } = {}
			local function walk(nodes: { any })
				for _, node in nodes do
					t.truthy(node.count > 0, `{node.path} vazio`)
					local kids = Index.children(index, node.path)
					if #kids == 0 then
						for _, id in Index.items(index, node.path) do
							reached[id] = true
						end
					end
					walk(kids)
				end
			end
			walk(Index.mains(index))
			for _, item in Catalog.all() do
				t.truthy(reached[item.id], `{item.id} não aparece em nenhum fim de caminho`)
			end
		end)

		t.it("variações do mesmo cartão têm preço, tamanho e camada iguais", function()
			for id, family in index.families do
				local a, b = Catalog.get(family[1]) :: any, Catalog.get(id) :: any
				t.eq(b.price, a.price, `{id}: preço`)
				t.eq(b.layer, a.layer, `{id}: camada`)
				t.eq(b.special, a.special, `{id}: função`)
				t.eq(b.w * 100 + b.d, a.w * 100 + a.d, `{id}: tamanho`)
			end
		end)

		t.it("os letreiros de loja ficam num cartão, e o filtro tira só a variação", function()
			local cards = Index.cards(index, Index.items(index, "signs.store"))
			t.eq(#cards, 1)
			t.eq(#cards[1], 12)
			local few = Index.cards(index, { "store_sign_bank", "store_sign_gym", "bench" })
			t.eq(#few, 2)
			t.eq(#few[1], 2)
		end)

		t.it("exemplos do Breno: Decoração por Shopping e cozinha do Restaurante", function()
			local mall = {}
			for _, node in Index.children(index, "decor.amb_mall") do
				mall[node.path] = true
			end
			t.truthy(mall["decor.amb_mall.decor_water"], "água no Shopping")
			local kitchen = Index.items(index, "functional.seg_restaurant.functional_production")
			t.truthy(table.find(kitchen, "stove"), "fogão")
			t.truthy(table.find(kitchen, "griddle"), "chapa")
			t.falsy(table.find(kitchen, "treadmill"), "esteira não é de restaurante")
			t.eq(
				Index.parent("functional.seg_restaurant.functional_production"),
				"functional.seg_restaurant"
			)
			t.eq(Index.parent("functional"), nil)
		end)

		t.it("peça nova traz as etiquetas no próprio item", function()
			local extra = Index.new({
				{ id = "a", tags = { at = { "decor.water.pools" }, family = "a" } },
				{ id = "b", tags = { at = { "decor.water.pools" }, family = "a" } },
			}, {
				MAIN = { "decor" },
				PLACES = {},
				SEGMENTS = {},
				STYLES = {},
				FAMILIES = {},
				SEGMENT_ORDER = {},
				STYLE_ORDER = {},
			})
			t.eq(Index.count(extra, "decor"), 1)
			t.eq(#Index.items(extra, "decor.water"), 2)
		end)

		t.it("ficha mostra o nome da subcategoria quando a divisão é única", function()
			local function pt(key: string): string
				return Strings.get(key, "pt-br")
			end
			t.eq(Index.placeName("functional.cooling.all", pt), "Refrigeração")
			for id, tag in index.tags do
				for _, at in tag.at do
					local main = string.match(at, "^[^%.]+") :: string
					t.truthy(Index.placeName(at, pt) ~= pt("cat." .. main), `{id}: {at} sem nome`)
				end
			end
		end)
	end)
end
