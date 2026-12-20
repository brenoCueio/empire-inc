local Ledger = require("../../src/server/Core/Ledger")
local ProfileSchema = require("../../src/server/Core/ProfileSchema")

local counter = 0
local function tx(fields)
	counter += 1
	fields.id = fields.id or `tx{counter}`
	fields.reason = fields.reason or "teste"
	fields.category = fields.category or "admin"
	return fields
end

local function withShop()
	local p = ProfileSchema.default(1)
	p.businesses.shop =
		{ cash = 0, revenue = 0, expenses = 0, kind = "Minimarket", ownerUserId = 1, partners = {} }
	return p
end

return function(t)
	t.describe("Ledger (livro-caixa)", function()
		t.it("credita o patrimônio pessoal e registra ganho", function()
			local p = ProfileSchema.default(1)
			t.truthy(
				Ledger.apply(p, tx({ to = "personal", amount = 1000, category = "income" }), 1)
			)
			t.eq(p.personal.cash, 6000)
			t.eq(p.personal.lifetimeEarned, 1000)
			t.eq(#p.ledger.log, 1)
		end)

		t.it("nunca deixa saldo negativo", function()
			local p = ProfileSchema.default(1)
			local ok, err =
				Ledger.apply(p, tx({ from = "personal", amount = 5001, category = "spend" }), 1)
			t.falsy(ok)
			t.eq(err, "insufficient_funds")
			t.eq(p.personal.cash, 5000)
		end)

		t.it("nunca passa do teto", function()
			local p = ProfileSchema.default(1)
			p.personal.cash = Ledger.MAX_BALANCE - 10
			local ok, err = Ledger.apply(p, tx({ to = "personal", amount = 11 }), 1)
			t.falsy(ok)
			t.eq(err, "balance_cap")
		end)

		t.it(
			"recusa valores inválidos (zero, negativo, fração, NaN, infinito, texto)",
			function()
				for _, bad in { 0, -5, 1.5, 0 / 0, math.huge, "100" } do
					local p = ProfileSchema.default(1)
					local ok, err = Ledger.apply(p, tx({ to = "personal", amount = bad }), 1)
					t.falsy(ok, `amount={bad}`)
					t.eq(err, "invalid_amount")
				end
			end
		)

		t.it("mesmo id de transação não é aplicado duas vezes", function()
			local p = ProfileSchema.default(1)
			t.truthy(Ledger.apply(p, tx({ id = "same", to = "personal", amount = 10 }), 1))
			local ok, err = Ledger.apply(p, tx({ id = "same", to = "personal", amount = 10 }), 1)
			t.falsy(ok)
			t.eq(err, "duplicate")
			t.eq(p.personal.cash, 5010)
		end)

		t.it("faturamento e despesa ficam no caixa da empresa, separados do pessoal", function()
			local p = withShop()
			t.truthy(
				Ledger.apply(p, tx({ to = "business:shop", amount = 300, category = "revenue" }), 1)
			)
			t.truthy(
				Ledger.apply(
					p,
					tx({ from = "business:shop", amount = 120, category = "expense" }),
					1
				)
			)
			t.eq(p.businesses.shop.cash, 180)
			t.eq(p.businesses.shop.revenue, 300)
			t.eq(p.businesses.shop.expenses, 120)
			t.eq(Ledger.profit(p, "shop"), 180)
			t.eq(p.personal.cash, 5000, "pessoal não muda")
		end)

		t.it("transferência é atômica: falha não muda nenhuma conta", function()
			local p = withShop()
			local ok = Ledger.apply(
				p,
				tx({ from = "business:shop", to = "personal", amount = 1, category = "transfer" }),
				1
			)
			t.falsy(ok)
			t.eq(p.businesses.shop.cash, 0)
			t.eq(p.personal.cash, 5000)
		end)

		t.it("aporte do dono: pessoal -> empresa", function()
			local p = withShop()
			t.truthy(Ledger.apply(
				p,
				tx({
					from = "personal",
					to = "business:shop",
					amount = 2000,
					category = "transfer",
				}),
				1
			))
			t.eq(p.personal.cash, 3000)
			t.eq(p.businesses.shop.cash, 2000)
			t.eq(p.businesses.shop.revenue, 0, "aporte não é faturamento")
		end)

		t.it("conta inexistente ou igual nos dois lados é recusada", function()
			local p = withShop()
			t.eq(
				select(2, Ledger.apply(p, tx({ to = "business:nope", amount = 1 }), 1)),
				"unknown_account"
			)
			t.eq(
				select(
					2,
					Ledger.apply(p, tx({ from = "personal", to = "personal", amount = 1 }), 1)
				),
				"invalid_accounts"
			)
			t.eq(select(2, Ledger.apply(p, tx({ amount = 1 }), 1)), "invalid_accounts")
		end)

		t.it("log de auditoria e ids recentes têm tamanho limitado", function()
			local p = ProfileSchema.default(1)
			for _ = 1, 150 do
				Ledger.apply(p, tx({ to = "personal", amount = 1 }), 1)
			end
			t.eq(#p.ledger.log, Ledger.AUDIT_LOG_LIMIT)
			t.eq(#p.ledger.recentTxIds, Ledger.RECENT_TX_LIMIT)
			t.truthy(ProfileSchema.validate(p))
		end)
	end)
end
