local ProfileSchema = require("../../src/server/Core/ProfileSchema")
local ReceiptProcessor = require("../../src/server/Core/ReceiptProcessor")
local MemoryStore = require("../mocks/MemoryStore")

local function setup()
	local env = {
		ledger = MemoryStore.new(),
		profile = ProfileSchema.default(1),
		online = true,
		saveOk = true,
		grants = 0,
	}
	env.deps = {
		ledgerStore = env.ledger,
		getProfile = function()
			return if env.online then env.profile else nil
		end,
		saveProfile = function()
			return env.saveOk
		end,
		grant = function(profile)
			env.grants += 1
			profile.personal.diamonds += 100
			return true
		end,
		now = function()
			return 1
		end,
	}
	return env
end

local receipt = { PurchaseId = "p-1", PlayerId = 1, ProductId = 55 }

return function(t)
	t.describe("ReceiptProcessor (compras com Robux)", function()
		t.it("entrega uma vez e grava no livro permanente", function()
			local env = setup()
			t.eq(ReceiptProcessor.process(receipt, env.deps), "granted")
			t.eq(env.profile.personal.diamonds, 100)
			t.eq(env.ledger:peek("purchase_p-1").status, "granted")
			t.eq(env.profile.receipts.pending["p-1"], nil)
		end)

		t.it("recibo repetido não entrega de novo, mesmo muito tempo depois", function()
			local env = setup()
			ReceiptProcessor.process(receipt, env.deps)
			for _ = 1, 500 do
				ReceiptProcessor.process(
					{ PurchaseId = tostring(math.random()), PlayerId = 1, ProductId = 55 },
					env.deps
				)
			end
			local grantsBefore = env.grants
			t.eq(ReceiptProcessor.process(receipt, env.deps), "granted")
			t.eq(env.grants, grantsBefore, "não entregou de novo")
		end)

		t.it("jogador fora do servidor: Roblox tenta depois", function()
			local env = setup()
			env.online = false
			t.eq(ReceiptProcessor.process(receipt, env.deps), "not_processed")
			t.eq(env.grants, 0)
		end)

		t.it(
			"falha ao salvar o perfil: não confirma e não entrega duas vezes na nova tentativa",
			function()
				local env = setup()
				env.saveOk = false
				t.eq(ReceiptProcessor.process(receipt, env.deps), "not_processed")
				env.saveOk = true
				t.eq(ReceiptProcessor.process(receipt, env.deps), "granted")
				t.eq(env.grants, 1)
				t.eq(env.profile.personal.diamonds, 100)
			end
		)

		t.it("queda entre salvar o perfil e gravar o livro: não duplica", function()
			local env = setup()
			local realUpdate = env.ledger.update
			env.ledger.update = function()
				return false, nil
			end
			t.eq(ReceiptProcessor.process(receipt, env.deps), "not_processed")
			env.ledger.update = realUpdate
			t.eq(ReceiptProcessor.process(receipt, env.deps), "granted")
			t.eq(env.grants, 1)
		end)

		t.it("falha ao ler o livro: não entrega", function()
			local env = setup()
			env.ledger.failNext = 1
			t.eq(ReceiptProcessor.process(receipt, env.deps), "not_processed")
			t.eq(env.grants, 0)
		end)
	end)
end
