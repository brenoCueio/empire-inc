local ProfileSchema = require("../../src/server/Core/ProfileSchema")

return function(t)
	t.describe("ProfileSchema", function()
		t.it("cria perfil padrão válido com E$ 5.000 no patrimônio pessoal", function()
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
			local original = ProfileSchema.CURRENT_VERSION
			ProfileSchema._setMigrations({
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
			ProfileSchema._setMigrations({}, original)
			t.eq(err, nil)
			t.eq(migrated.schemaVersion, 3)
			t.eq(migrated.personal.cash, 777)
			t.eq(migrated.stats.likes, 0)
		end)

		t.it("migração com erro não carrega o perfil", function()
			local original = ProfileSchema.CURRENT_VERSION
			ProfileSchema._setMigrations({
				[1] = function()
					error("bug")
				end,
			}, 2)
			local p = ProfileSchema.default(1)
			p.schemaVersion = 1
			local migrated, err = ProfileSchema.migrate(p)
			ProfileSchema._setMigrations({}, original)
			t.eq(migrated, nil)
			t.eq(err, "migration_failed")
		end)

		t.it("migração faltando é detectada", function()
			local original = ProfileSchema.CURRENT_VERSION
			ProfileSchema._setMigrations({}, 2)
			local p = ProfileSchema.default(1)
			p.schemaVersion = 1
			local _, err = ProfileSchema.migrate(p)
			ProfileSchema._setMigrations({}, original)
			t.eq(err, "missing_migration")
		end)
	end)
end
