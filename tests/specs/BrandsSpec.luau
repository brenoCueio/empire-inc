--!strict
-- Marcas (Config/Brands, BrandKits, CupBuild): onde cada marca pode aparecer,
-- peças dentro da pegada, copo igual ao pedido e cliente com copo na mesa.
local roblox = require("@lune/roblox")
local BrandKits = require("../../src/shared/Config/BrandKits")
local Brands = require("../../src/shared/Config/Brands")
local CupBuild = require("../../src/shared/Build/CupBuild")
local Estate = require("../../src/shared/Config/Estate")
local Products = require("../../src/shared/Config/Products")
local RecipeLogic = require("../../src/shared/Logic/RecipeLogic")
local ShopLogic = require("../../src/shared/Logic/ShopLogic")
local Store = require("../../src/shared/Config/Store")
local Strings = require("../../src/shared/Localization/Strings")

local rbx = {
	Instance = roblox.Instance,
	Vector3 = roblox.Vector3,
	CFrame = roblox.CFrame,
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
}

return function(t: any)
	t.describe("Marcas próprias", function()
		t.it("marca real: só no Studio; na TESTE e na produção entra a fictícia", function()
			t.falsy(Brands.allowed("bigacai", "test", false))
			t.truthy(Brands.allowed("bigacai", "dev", true))
			t.falsy(Brands.allowed("bigacai", "prod", false))
			-- Lugar desconhecido pode ser a produção sem PlaceId preenchido.
			t.falsy(Brands.allowed("bigacai", "dev", false))
			t.eq((Brands.look("bigacai", "prod", false) :: any).id, "casaroxa")
			t.eq((Brands.look("bigacai", "test", false) :: any).id, "casaroxa")
			t.eq((Brands.look("bigacai", "dev", true) :: any).id, "bigacai")
			t.eq(#Brands.enabled("test", false), 0)
			for id, b in Brands.LIST do
				t.eq(b.id, id)
				if b.status == "pending" then
					t.falsy(Brands.allowed(id, "dev", true), id)
				end
				if b.standIn then
					t.falsy((Brands.LIST[b.standIn] :: any).real, id)
				end
			end
		end)

		t.it("textos: genérico por padrão, nome da marca só quando liberada", function()
			local key = "product.acai_big_copao"
			t.eq(Strings.get(key, "pt-br"), "Copão de açaí da casa")
			Strings.useBrands(Brands.enabled("dev", true))
			t.eq(Strings.get(key, "pt-br"), "Big Copão")
			Strings.useBrands(Brands.enabled("prod", false))
			t.eq(Strings.get(key, "pt-br"), "Copão de açaí da casa")
			for name, tab in Strings.TABLES do
				for k, v in tab :: any do
					if string.find(v, "Big Aça", 1, true) then
						t.truthy(string.find(k, "@bigacai", 1, true), `{name} {k}`)
					end
				end
			end
		end)

		t.it("peças da marca cabem na pegada e têm pelo menos um ponto de marca", function()
			for _, kit in BrandKits.LIST do
				local W, D = kit.w * Estate.CELL / 2, kit.d * Estate.CELL / 2
				local spots = 0
				for _, p in kit.pieces do
					local where = `{kit.id}.{p.n}`
					spots += if p.brand then 1 else 0
					if p.r == nil then
						t.truthy(math.abs(p.p[1]) + p.s[1] / 2 <= W + 0.01, `{where}: largura`)
						t.truthy(math.abs(p.p[3]) + p.s[3] / 2 <= D + 0.01, `{where}: fundura`)
						t.truthy(p.p[2] - p.s[2] / 2 >= -0.01, `{where}: abaixo do piso`)
						t.truthy(p.p[2] + p.s[2] / 2 <= Estate.FLOOR_HEIGHT, `{where}: na laje`)
					end
				end
				t.truthy(spots > 0 or kit.id == "bigacai_table", kit.id)
				if Store.STATIONS[kit.id] then
					local top = false
					for _, p in kit.pieces do
						top = top or p.n == "Top"
					end
					t.truthy(top, `{kit.id}: sem tampo para montar o copo`)
				end
			end
		end)

		t.it("toda marca fictícia das mercadorias tem embalagem própria", function()
			for _, p in Products.LIST :: any do
				if p.brand then
					t.truthy(Brands.PACKAGING[p.brand], `{p.brand} sem cor em Brands.PACKAGING`)
				end
			end
		end)
	end)

	t.describe("Copo em camadas (CupBuild)", function()
		t.it("mostra o sabor, o que foi pedido e o que já vem na receita", function()
			local look = CupBuild.decode(RecipeLogic.code({
				size = "acai_500",
				flavor = "cream_choco",
				extras = { granola = 20 },
			})) :: any
			t.eq(look.cup, "cup_500")
			t.eq(look.flavor, "cream_choco")
			t.eq(table.concat(look.solids, ","), "granola")
			local big = CupBuild.decode("acai_big_copao||") :: any
			t.eq(table.concat(big.solids, ","), "banana,granola,milk_powder")
			t.eq(table.concat(big.sauces, ","), "hazelnut")
			t.eq(CupBuild.decode("ice_cone1||"), nil)
			t.eq(CupBuild.decode(7), nil)
		end)

		t.it("cada etapa soma peças; completo até 11, de longe 4", function()
			for _, size in RecipeLogic.ACAI.sizes do
				local look =
					CupBuild.decode(`{size.id}|cream|gummies,peanut,syrup,condensed`) :: any
				local cf, last = roblox.CFrame.new(0, 0, 0), 0
				for step = 1, CupBuild.STEPS do
					local n = #CupBuild.parts(rbx, look, cf, step)
					t.truthy(n >= last, size.id)
					last = n
				end
				t.truthy(last <= 11, `{size.id}: {last} peças`)
				t.eq(#CupBuild.parts(rbx, look, cf, nil, true), 4)
			end
		end)

		t.it("todo sabor e complemento tem cor", function()
			for _, k in RecipeLogic.ACAI.flavors do
				t.truthy(CupBuild.COLORS[k], k)
			end
			for k in RecipeLogic.ACAI.extras do
				t.truthy(CupBuild.COLORS[k], k)
			end
		end)
	end)

	t.describe("Açaí à mesa", function()
		-- Meia hora de loja com a estação sempre cheia.
		local function play(withTable: boolean): any
			local x = 7919
			local function rng(): number
				x = (x * 16807) % 2147483647
				return x / 2147483647
			end
			local shop: any = {
				open = true,
				shelves = {},
				stock = {},
				prices = {},
				station = { ac = {} },
				xp = 0,
				level = 1,
				rating = { avg = 5, n = 0 },
				stats = { sales = 0, units = 0, customers = 0, lost = 0 },
			}
			local layout: any = {
				door = { i = "wall_door", x = 1, z = 0, r = 0, t = 1 },
				till = { i = "checkout", x = 2, z = 2, r = 0, t = 1 },
				ac = { i = "bigacai_station", x = 6, z = 3, r = 0, t = 1 },
			}
			if withTable then
				layout.mesa = { i = "bigacai_table", x = 9, z = 6, r = 0, t = 1 }
			end
			local sim = ShopLogic.newSim()
			local out = { sales = 0, cups = 0, dine = 0, dirty = 0, bad = 0 }
			for _ = 1, 1800 do
				for k in RecipeLogic.ACAI.cost do
					shop.station.ac[k] = Store.STATION_CAP[k]
				end
				for _, e in ShopLogic.step(sim, shop, layout, 1, rng, Products, Store) :: any do
					if e.kind == "sale" and e.units > 0 then
						out.sales += 1
						for _, code in e.cups or {} do
							out.cups += 1
							out.bad += if CupBuild.decode(code) then 0 else 1
						end
					elseif e.kind == "dine" then
						out.dine += 1
					end
				end
				out.dirty += if next(sim.dirty or {}) then 1 else 0
			end
			return out
		end

		t.it("venda leva o copo; com mesa alguns sentam e a mesa fica limpa", function()
			local bare, seated = play(false), play(true)
			t.truthy(bare.sales > 20 and bare.cups >= bare.sales, `{bare.cups} copos`)
			t.eq(bare.bad + seated.bad, 0)
			t.eq(bare.dine, 0)
			t.truthy(seated.dine > 0, "ninguém sentou")
			t.eq(seated.dirty, 0)
			-- Mesa não derruba o movimento.
			t.truthy(seated.sales >= bare.sales * 0.9, `{seated.sales} de {bare.sales}`)
			print(
				`    açaí: {bare.sales} vendas sem mesa, {seated.sales} com mesa ({seated.dine} sentaram)`
			)
		end)
	end)
end
