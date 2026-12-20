local ProfileSchema = require("../../src/server/Core/ProfileSchema")
local ProfileSession = require("../../src/server/Core/ProfileSession")
local MemoryStore = require("../mocks/MemoryStore")

local function server(store, jobId, clock, backupStore)
	return ProfileSession.new({
		store = store,
		backupStore = backupStore,
		schema = ProfileSchema,
		jobId = jobId,
		now = function()
			return clock.now
		end,
		lockTimeout = 300,
	})
end

return function(t)
	t.describe("ProfileSession (trava de sessão)", function()
		t.it("jogador novo recebe perfil padrão e a trava do servidor", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a = server(store, "A", clock)
			local session, status = a:load("user_1")
			t.eq(status, "new")
			t.eq(session.data.personal.cash, 5000)
			t.eq(store:peek("user_1").meta.lock.jobId, "A")
		end)

		t.it("salvar e carregar de novo devolve exatamente os mesmos dados", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a = server(store, "A", clock)
			local session = a:load("user_1")
			session.data.personal.cash = 123456
			session.data.businesses.shop = {
				cash = 50,
				revenue = 900,
				expenses = 850,
				kind = "Minimarket",
				ownerUserId = 1,
				partners = {},
			}
			t.eq(a:save(session, true), "ok")
			local b = server(store, "B", clock)
			local again, status = b:load("user_1")
			t.eq(status, "ok")
			t.eq(again.data.personal.cash, 123456)
			t.eq(again.data.businesses.shop.revenue, 900)
		end)

		t.it("segundo servidor NÃO carrega enquanto o primeiro tem a trava", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a, b = server(store, "A", clock), server(store, "B", clock)
			a:load("user_1")
			clock.now += 10
			local session, status = b:load("user_1")
			t.eq(session, nil)
			t.eq(status, "locked")
		end)

		t.it(
			"depois que o primeiro solta a trava, o segundo carrega o progresso atualizado",
			function()
				local store, clock = MemoryStore.new(), { now = 1000 }
				local a, b = server(store, "A", clock), server(store, "B", clock)
				local s1 = a:load("user_1")
				s1.data.personal.cash = 9999
				a:save(s1, true)
				clock.now += 2
				local s2, status = b:load("user_1")
				t.eq(status, "ok")
				t.eq(s2.data.personal.cash, 9999)
			end
		)

		t.it("trava de servidor que caiu expira e pode ser assumida", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a, b = server(store, "A", clock), server(store, "B", clock)
			a:load("user_1")
			clock.now += 301
			local _, status = b:load("user_1")
			t.eq(status, "ok")
		end)

		t.it("servidor que perdeu a trava não grava (impede duplicação)", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a, b = server(store, "A", clock), server(store, "B", clock)
			local old = a:load("user_1")
			clock.now += 301
			local fresh = b:load("user_1")
			fresh.data.personal.cash = 1
			b:save(fresh, false)
			old.data.personal.cash = 999999 -- servidor antigo tentando gravar dinheiro duplicado
			t.eq(a:save(old, false), "lost_lock")
			t.truthy(old.lostLock)
			t.eq(store:peek("user_1").data.personal.cash, 1)
			t.eq(a:save(old, false), "lost_lock", "continua bloqueado")
		end)

		t.it("autosave renova a trava e impede que ela expire", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a, b = server(store, "A", clock), server(store, "B", clock)
			local s = a:load("user_1")
			for _ = 1, 10 do
				clock.now += 60
				t.eq(a:save(s, false), "ok")
			end
			local _, status = b:load("user_1")
			t.eq(status, "locked")
		end)

		t.it("falha de leitura nunca vira perfil novo", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a = server(store, "A", clock)
			local s = a:load("user_1")
			s.data.personal.cash = 50000
			a:save(s, true)
			store.failNext = 1
			local session, status = a:load("user_1")
			t.eq(session, nil)
			t.eq(status, "error")
			t.eq(store:peek("user_1").data.personal.cash, 50000)
		end)

		t.it("perfil inválido não é gravado e o último estado bom permanece", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			local a = server(store, "A", clock)
			local s = a:load("user_1")
			s.data.personal.cash = 700
			a:save(s, false)
			s.data.personal.cash = -50
			t.eq(a:save(s, false), "invalid")
			t.eq(store:peek("user_1").data.personal.cash, 700)
		end)

		t.it("registro corrompido não é sobrescrito", function()
			local store, clock = MemoryStore.new(), { now = 1000 }
			store:update("user_1", function()
				return { lixo = true }
			end)
			local a = server(store, "A", clock)
			local session, status = a:load("user_1")
			t.eq(session, nil)
			t.eq(status, "corrupt")
			t.eq(store:peek("user_1").lixo, true)
		end)

		t.it("faz backup diário do perfil numa store separada", function()
			local store, backups, clock = MemoryStore.new(), MemoryStore.new(), { now = 100000 }
			local a = server(store, "A", clock, backups)
			local s = a:load("user_1")
			s.data.personal.cash = 4242
			a:save(s, true)
			clock.now += 86401 -- um dia depois
			local b = server(store, "B", clock, backups)
			local s2 = b:load("user_1")
			t.eq(backups:peek("user_1").data.personal.cash, 4242)
			b:save(s2, true)
			t.eq(store:peek("user_1").meta.lastBackupAt, clock.now)
			local writes = backups.writes
			b:load("user_1")
			t.eq(backups.writes, writes, "não repete backup no mesmo dia")
		end)
	end)
end
