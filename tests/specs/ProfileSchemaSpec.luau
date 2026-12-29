local Estate = require("../../src/shared/Config/Estate")
local EstateLogic = require("../../src/shared/Logic/EstateLogic")
local ProfileSchema = require("../../src/server/Core/ProfileSchema")

return function(t)
	t.describe("ProfileSchema", function()
		t.it("cria perfil padrão válido com $5.000 no patrimônio pessoal", function()
			local p = ProfileSchema.default(100)
			t.eq(p.personal.cash, 5000)
			t.eq(p.schemaVersion, ProfileSchema.CURRENT_VERSION)
			t.truthy(ProfileSchema.validate(p))
		end)

		t.it("perfis padrão não compartilham tabelas", function()
			local a = ProfileSchema.default(1)
			local b = ProfileSchema.default(1)
			a.businesses.x = { cash = 1 }
			t.eq(b.businesses.x, nil)
		end)

		t.it("recusa saldo negativo, fracionado, NaN e acima do teto", function()
			for _, bad in { -1, 1.5, 0 / 0, ProfileSchema.MAX_BALANCE + 1 } do
				local p = ProfileSchema.default(1)
				p.personal.cash = bad
				t.falsy((ProfileSchema.validate(p)), `cash={bad}`)
			end
		end)

		t.it("cores salvas e pedido de retirada (29/12) validados", function()
			local p = ProfileSchema.default(1)
			p.settings.sw = { { c = 3, m = 2 }, { c = 1 } }
			p.shop.pickup = { id = "o1", p = "pasta", n = 30, got = 12 }
			t.truthy(ProfileSchema.validate(p))
			p.settings.sw = { { c = 1.5 } }
			t.falsy((ProfileSchema.validate(p)))
			p.settings.sw = nil
			p.shop.pickup = { id = "o1", p = "pasta", n = 30, got = 30 }
			t.falsy((ProfileSchema.validate(p)))
			p.shop.pickup = { id = "o1", p = "pasta", n = 999, got = 0 }
			t.falsy((ProfileSchema.validate(p)))
		end)

		t.it("recusa caixa de empresa inválido", function()
			local p = ProfileSchema.default(1)
			p.businesses.b1 = { cash = -5, revenue = 0, expenses = 0 }
			t.falsy((ProfileSchema.validate(p)))
		end)

		t.it("não carrega perfil salvo por versão mais nova do código", function()
			local p = ProfileSchema.default(1)
			p.schemaVersion = ProfileSchema.CURRENT_VERSION + 1
			local data, err = ProfileSchema.migrate(p)
			t.eq(data, nil)
			t.eq(err, "newer_version")
		end)

		t.it("aplica migrações em sequência (v1 -> v2 -> v3) sem perder dados", function()
			local savedList, savedVersion = ProfileSchema._setMigrations({
				[1] = function(p)
					p.stats = { visits = 0 }
					return p
				end,
				[2] = function(p)
					p.stats.likes = 0
					return p
				end,
			}, 3)
			local p = ProfileSchema.default(1)
			p.schemaVersion = 1
			p.personal.cash = 777
			local migrated, err = ProfileSchema.migrate(p)
			ProfileSchema._setMigrations(savedList, savedVersion)
			t.eq(err, nil)
			t.eq(migrated.schemaVersion, 3)
			t.eq(migrated.personal.cash, 777)
			t.eq(migrated.stats.likes, 0)
		end)

		t.it("migração com erro não carrega o perfil", function()
			local savedList, savedVersion = ProfileSchema._setMigrations({
				[1] = function()
					error("bug")
				end,
			}, 2)
			local p = ProfileSchema.default(1)
			p.schemaVersion = 1
			local migrated, err = ProfileSchema.migrate(p)
			ProfileSchema._setMigrations(savedList, savedVersion)
			t.eq(migrated, nil)
			t.eq(err, "migration_failed")
		end)

		t.it("v1 -> v3 real: perfil antigo ganha território com a parcela central", function()
			local p = ProfileSchema.default(1)
			p.schemaVersion = 1
			p.tutorial = nil
			p.estate = nil
			p.deeds = { d1 = { size = "P", district = "Centro", createdAt = 1 } }
			p.personal.cash = 4321
			local migrated, err = ProfileSchema.migrate(p)
			t.eq(err, nil)
			t.eq(migrated.schemaVersion, ProfileSchema.CURRENT_VERSION)
			t.eq(migrated.tutorial.step, "welcome")
			t.eq(migrated.personal.cash, 4321)
			t.eq(migrated.deeds, nil)
			t.truthy(migrated.estate.parcels["2,0"])
			t.eq(migrated.estate.floors, 1)
			t.truthy(ProfileSchema.validate(migrated))
		end)

		t.it("v3 -> v4: território recomeça na frente e devolve tudo o que foi gasto", function()
			local p = ProfileSchema.default(1)
			p.schemaVersion = 3
			p.personal.cash = 1000
			p.estate = {
				parcels = { ["2,2"] = true, ["2,1"] = true, ["1,2"] = true },
				cashBought = 2,
				floors = 3,
				premiumFloors = false,
				passes = { expansionI = true },
				layout = {
					p1 = { i = "wall", x = 40, z = 40, f = 0, r = 0, t = 1 },
					p2 = { i = "shelf", x = 41, z = 41, f = 0, r = 0, t = 1 },
					p3 = { i = "removido", x = 42, z = 42, f = 0, r = 0, t = 1 },
				},
				seq = 3,
			}
			local migrated, err = ProfileSchema.migrate(p)
			t.eq(err, nil)
			t.eq(migrated.schemaVersion, ProfileSchema.CURRENT_VERSION)
			t.eq(migrated.personal.cash, 1000 + 7_500 + 12_000 + 60 + 220)
			t.truthy(migrated.estate.parcels["2,0"])
			t.falsy(migrated.estate.parcels["2,2"])
			t.eq(migrated.estate.floors, 3)
			t.eq(migrated.estate.seq, 3)
			t.eq(next(migrated.estate.layout), nil)
			t.eq(next(migrated.estate.passes), nil)
			t.truthy(ProfileSchema.validate(migrated))
		end)

		t.it("v4 -> v5: ganha loja vazia e caixa do minimercado, sem perder nada", function()
			local p = ProfileSchema.default(1)
			p.schemaVersion = 4
			p.shop = nil
			p.businesses = {}
			p.personal.cash = 4242
			p.estate.layout = { p1 = { i = "wall", x = 40, z = 0, f = 0, r = 0, t = 1 } }
			local migrated, err = ProfileSchema.migrate(p)
			t.eq(err, nil)
			t.eq(migrated.schemaVersion, ProfileSchema.CURRENT_VERSION)
			t.eq(migrated.personal.cash, 4242)
			t.truthy(migrated.estate.layout.p1)
			t.eq(migrated.businesses.minimarket.cash, 0)
			t.eq(migrated.shop.lotSeq, 0)
			t.truthy(ProfileSchema.validate(migrated))
		end)

		t.it("v5 -> v6: estoque e lotes ficam; loja ganha prateleiras fechada", function()
			local p = ProfileSchema.default(1)
			p.schemaVersion = 5
			p.shop = { stock = { soda_can = 3 }, deliveries = {}, lotSeq = 2 }
			local migrated, err = ProfileSchema.migrate(p)
			t.eq(err, nil)
			t.eq(migrated.shop.stock.soda_can, 3)
			t.eq(migrated.shop.lotSeq, 2)
			t.eq(migrated.shop.open, false)
			t.eq(migrated.shop.stats.sales, 0)
			t.eq(migrated.shop.level, 1)
			t.eq(next(migrated.shop.prices), nil)
			t.truthy(ProfileSchema.validate(migrated))
		end)

		t.it("v10 -> v11: vagas do terreno viram direito permanente, sem cobrança", function()
			local p = ProfileSchema.default(1)
			p.schemaVersion = 10
			p.personal.cash = 777
			p.estate.spots = nil
			p.estate.seq = 4
			p.estate.layout = {
				p1 = { i = "parking_spot", x = 47, z = 0, f = 0, r = 0, t = 9 },
				p2 = { i = "parking_spot", x = 50, z = 0, r = 0, t = 9, c = 3 },
				p3 = { i = "shelf", x = 44, z = 8, f = 0, r = 1, t = 9 },
			}
			local migrated, err = ProfileSchema.migrate(p)
			t.eq(err, nil)
			t.eq(migrated.estate.spots, 2)
			t.eq(migrated.personal.cash, 777)
			t.eq(migrated.estate.layout.p1.o, true)
			t.eq(migrated.estate.layout.p2.c, 3)
			t.eq(migrated.estate.layout.p3.o, nil)
			t.eq(migrated.estate.seq, 4)
			t.truthy(ProfileSchema.validate(migrated))
			migrated.estate.spots = -1
			t.falsy(ProfileSchema.validate(migrated))
			local empty = ProfileSchema.default(1)
			empty.schemaVersion = 10
			empty.estate.spots = nil
			t.eq(ProfileSchema.migrate(empty).estate.spots, 0)
		end)

		t.it("perfil com loja corrompida não é salvo", function()
			local p = ProfileSchema.default(1)
			p.shop.stock.soda_can = -3
			t.falsy(ProfileSchema.validate(p))
			p = ProfileSchema.default(1)
			p.shop.deliveries.L1 = { p = "soda_can", b = 0, due = 1, cost = 1 }
			t.falsy(ProfileSchema.validate(p))
		end)

		t.it("v2 -> v3 real: quem terminou o tutorial continua com ele terminado", function()
			local p = ProfileSchema.default(1)
			p.schemaVersion = 2
			p.estate = nil
			p.deeds = {}
			p.tutorial = { step = "done" }
			local migrated, err = ProfileSchema.migrate(p)
			t.eq(err, nil)
			t.eq(migrated.tutorial.step, "done")
			t.truthy(ProfileSchema.validate(migrated))
		end)

		t.it("limites do território batem com Config.Estate", function()
			t.eq(ProfileSchema.ESTATE_PARCELS, Estate.PARCELS)
			t.eq(ProfileSchema.ESTATE_MAX_FLOORS, Estate.MAX_FLOORS)
		end)

		t.it(
			"território padrão é igual ao EstateLogic.new (servidor e testes concordam)",
			function()
				local a = ProfileSchema.defaultEstate()
				local b = EstateLogic.new(Estate)
				t.eq(a.cashBought, b.cashBought)
				t.eq(a.floors, b.floors)
				t.eq(a.premiumFloors, b.premiumFloors)
				t.eq(a.seq, b.seq)
				local ka, kb = {}, {}
				for k in a.parcels do
					table.insert(ka, k)
				end
				for k in b.parcels do
					table.insert(kb, k)
				end
				t.eq(table.concat(ka, ";"), table.concat(kb, ";"))
			end
		)

		t.it("recusa território corrompido (parcela fora da grade, item inválido)", function()
			local p = ProfileSchema.default(1)
			p.estate.parcels["9,9"] = true
			t.falsy((ProfileSchema.validate(p)))
			p = ProfileSchema.default(1)
			p.estate.layout.p1 = { i = "wall", x = "a", z = 0, r = 0, t = 0 }
			t.falsy((ProfileSchema.validate(p)))
			p = ProfileSchema.default(1)
			p.estate.floors = 99
			t.falsy((ProfileSchema.validate(p)))
			p = ProfileSchema.default(1)
			p.estate.layout.p1 = { i = "wall", x = 3, z = 4, f = 0, r = 1, t = 5 }
			p.estate.seq = 1
			t.truthy(ProfileSchema.validate(p))
		end)

		t.it("migração faltando é detectada", function()
			local savedList, savedVersion = ProfileSchema._setMigrations({}, 2)
			local p = ProfileSchema.default(1)
			p.schemaVersion = 1
			local _, err = ProfileSchema.migrate(p)
			ProfileSchema._setMigrations(savedList, savedVersion)
			t.eq(err, "missing_migration")
		end)
	end)
end
