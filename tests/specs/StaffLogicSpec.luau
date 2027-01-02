--[[
	Equipe com nome e candidatos (13.1): salário sai da velocidade, perfis
	antigos ganham equipe sem cobrança nova, candidatos mudam a cada vez.
]]
local StaffLogic = require("../../src/shared/Logic/StaffLogic")
local Store = require("../../src/shared/Config/Store")

return function(t)
	t.describe("Equipe e candidatos (13.1)", function()
		t.it("três candidatos, um de cada habilidade, salário pela velocidade", function()
			local list = StaffLogic.candidates("restocker", 5, 0)
			t.eq(#list, 3)
			for k, c in list do
				t.eq(c.k, k)
				t.eq(c.w, StaffLogic.salaryFor(5, c.v))
				t.truthy(#c.n > 3)
			end
			t.truthy(list[1].w <= list[2].w and list[2].w <= list[3].w, "mais rápido custa mais")
			t.eq(list[2].w, 5) -- experiente = salário de tabela
			-- Determinístico, e outra vez traz outros nomes.
			t.eq(StaffLogic.candidates("restocker", 5, 0)[1].n, list[1].n)
			local other = StaffLogic.candidates("restocker", 5, 1)
			t.truthy(
				other[1].n ~= list[1].n or other[2].n ~= list[2].n or other[3].n ~= list[3].n,
				"candidatos repetidos"
			)
		end)

		t.it("perfil antigo: contagem vira equipe experiente com o mesmo salário", function()
			local shop = { staff = { cashier = 2, stocker = 0, restocker = 1, cleaner = 0 } }
			StaffLogic.reconcile(shop, Store.STAFF_ROLES, Store.STAFF)
			t.eq(#shop.crew.cashier, 2)
			t.eq(#shop.crew.restocker, 1)
			local before = 2 * Store.STAFF.cashier.salary + Store.STAFF.restocker.salary
			t.eq(StaffLogic.salaryPerMinute(shop), before)
			t.truthy(StaffLogic.isValidCrew(shop.crew))
			shop.staff.cashier = 1
			StaffLogic.reconcile(shop, Store.STAFF_ROLES, Store.STAFF)
			t.eq(#shop.crew.cashier, 1)
		end)

		t.it(
			"drive-thru salvo com 2 atendentes vira 1, sem erro; frentista só se contratado",
			function()
				local shop = { staff = { cashier = 1, drivethru = 2 } }
				StaffLogic.reconcile(shop, Store.STAFF_ROLES, Store.STAFF)
				t.eq(shop.staff.drivethru, Store.STAFF.drivethru.max)
				t.eq(#shop.crew.drivethru, Store.STAFF.drivethru.max)
				t.eq(#shop.crew.attendant, 0)
				t.eq(
					StaffLogic.salaryPerMinute(shop),
					Store.STAFF.cashier.salary
						+ Store.STAFF.drivethru.max * Store.STAFF.drivethru.salary
				)
				t.truthy(StaffLogic.isValidCrew(shop.crew))
			end
		)

		t.it("veterano faz a tarefa em menos tempo", function()
			local shop = { crew = { restocker = { { n = "A", k = 3, v = 125, w = 6 } } } }
			t.eq(StaffLogic.taskSeconds(shop, "restocker", 1, 10), 8)
			t.eq(StaffLogic.taskSeconds(shop, "restocker", 2, 10), 10)
		end)

		t.it("equipe salva inválida é recusada", function()
			t.falsy(StaffLogic.isValidCrew({ cashier = { { n = "A", k = 1, v = 0, w = 1 } } }))
			t.falsy(StaffLogic.isValidCrew({ cashier = { { n = 3 } } }))
			t.truthy(StaffLogic.isValidCrew(nil))
		end)

		t.it("contratado não volta como candidato, em nenhuma função", function()
			local shop: any = { staff = { cashier = 0, restocker = 0 }, crew = {} }
			local specs = { cashier = { salary = 6 }, restocker = { salary = 5 } }
			for seq = 0, 30 do
				local role = if seq % 2 == 0 then "cashier" else "restocker"
				local list = StaffLogic.candidates(
					role,
					specs[role].salary,
					seq,
					StaffLogic.names(shop.crew)
				)
				local seen = {}
				for _, c in list do
					t.falsy(StaffLogic.names(shop.crew)[c.n], `{c.n} já contratado`)
					t.falsy(seen[c.n], `{c.n} repetido na lista`)
					seen[c.n] = true
				end
				shop.crew[role] = shop.crew[role] or {}
				table.insert(shop.crew[role], list[1 + seq % 3])
			end
		end)
		t.it("recepcionista, vendedor, bilheteiro e mecânico só com onde trabalhar", function()
			local empty = { a = { i = "checkout" } }
			for _, role in { "receptionist", "seller", "boxoffice", "mechanic" } do
				t.falsy(StaffLogic.hasWorkplace(role, empty, Store.STAFF_NEEDS), role)
			end
			t.truthy(StaffLogic.hasWorkplace("cashier", empty, Store.STAFF_NEEDS))
			t.truthy(
				StaffLogic.hasWorkplace(
					"receptionist",
					{ r = { i = "hotel_room_single" } },
					Store.STAFF_NEEDS
				)
			)
			t.truthy(
				StaffLogic.hasWorkplace("seller", { c = { i = "car_showcase" } }, Store.STAFF_NEEDS)
			)
			t.truthy(
				StaffLogic.hasWorkplace(
					"boxoffice",
					{ s = { i = "cinema_screen" } },
					Store.STAFF_NEEDS
				)
			)
			t.truthy(
				StaffLogic.hasWorkplace(
					"mechanic",
					{ b = { i = "service_bay" } },
					Store.STAFF_NEEDS
				)
			)
			for role in Store.STAFF_NEEDS do
				t.truthy(Store.STAFF[role] ~= nil, role)
			end
		end)
		t.it("hotel, concessionária e cinema: equipe melhora, nunca é exigência", function()
			-- Sem ninguém: ritmo e chance de base (o negócio segue sozinho).
			t.eq(StaffLogic.rate(0, Store.RECEPTION_RATE), 1)
			t.eq(
				StaffLogic.buyChance(Store.DEALER_BUY_CHANCE, 0, Store.SELLER_BONUS),
				Store.DEALER_BUY_CHANCE
			)
			-- Cada atendente soma; vendedores têm teto.
			t.eq(StaffLogic.rate(2, Store.RECEPTION_RATE), 1.5)
			t.truthy(StaffLogic.rate(1, Store.BOXOFFICE_RATE) > 1)
			t.truthy(StaffLogic.buyChance(0.55, 1, 0.15) > 0.55)
			t.eq(StaffLogic.buyChance(0.9, 5, 0.15), 0.95)
			t.eq(StaffLogic.rate(-3, 0.25), 1)
			-- Funções novas na lista, com uniforme e símbolo próprios.
			local UniformLogic = require("../../src/shared/Logic/UniformLogic")
			local symbols = {}
			for _, role in { "receptionist", "seller", "boxoffice" } do
				t.truthy(table.find(Store.STAFF_ROLES, role), role)
				t.truthy(Store.STAFF[role].max >= 1, role)
				local sym = UniformLogic.SYMBOLS[role]
				t.truthy(sym ~= nil and not symbols[sym], role)
				symbols[sym] = true
				local spec = UniformLogic.get(nil, role)
				local hasSymbol = false
				for _, part in UniformLogic.parts(spec, role) do
					hasSymbol = hasSymbol or part.name == "UniSymbol"
				end
				t.truthy(hasSymbol, `{role} tem símbolo no crachá`)
			end
		end)
		t.it("todo tipo de expositor e toda categoria de equipe têm texto pt e en", function()
			-- Teste de tela bbb77d0: "store.kind.kitchen: vazio (0/30)" cru.
			local Strings = require("../../src/shared/Localization/Strings")
			local keys = {}
			for _, d in Store.DISPLAYS do
				keys[`store.kind.{d.kind}`] = true
			end
			for _, cat in Store.STAFF_CATEGORIES do
				keys[`staff.cat.{cat.id}`] = true
			end
			for _, role in Store.STAFF_ROLES do
				keys[`staff.{role}`] = true
			end
			for key in keys do
				t.truthy(
					Strings.TABLES["pt-br"][key] and Strings.TABLES.en[key],
					`sem texto: {key}`
				)
			end
		end)
		t.it("toda função está em exatamente uma categoria", function()
			local seen: { [string]: number } = {}
			for _, cat in Store.STAFF_CATEGORIES do
				t.truthy(#cat.roles > 0, cat.id)
				for _, role in cat.roles do
					t.truthy(Store.STAFF[role] ~= nil, role)
					seen[role] = (seen[role] or 0) + 1
				end
			end
			for _, role in Store.STAFF_ROLES do
				t.eq(seen[role], 1, role)
			end
		end)

		t.it("depósito mais perto: o do mesmo andar ganha do que está logo abaixo", function()
			local ground = { X = 0, Y = 0, Z = 0 }
			local upstairs = { X = 60, Y = 32, Z = 0 }
			local spots = { ground, upstairs }
			t.eq(StaffLogic.nearest(spots, { X = 5, Y = 32, Z = 0 }), upstairs)
			t.eq(StaffLogic.nearest(spots, { X = 55, Y = 0, Z = 0 }), ground)
			t.eq(StaffLogic.nearest({}, ground), nil)
		end)
	end)
end
