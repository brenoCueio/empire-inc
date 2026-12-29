--[[
	Loja premium (DIRETRIZ_2026-12-29_INFRA §12 a §16): nada de cobrança real,
	valores exatos, regra de venda, melhor custo-benefício verdadeiro,
	histórico e recibo simulado sem duplicar.
]]
local CashPacks = require("../../src/shared/Config/CashPacks")
local Ledger = require("../../src/server/Core/Ledger")
local Logic = require("../../src/shared/Logic/PremiumLogic")
local Premium = require("../../src/shared/Config/Premium")
local ProfileSchema = require("../../src/server/Core/ProfileSchema")
local Strings = require("../../src/shared/Localization/Strings")

local function offer(id: string): any
	return Premium.get(id)
end

return function(kit)
	kit.describe("Loja premium", function()
		kit.it("cobrança real desligada e nenhum produto criado", function()
			kit.eq(Premium.REAL_PURCHASES, false)
			for _, o in Premium.OFFERS do
				kit.eq(o.robloxId, 0, o.id)
			end
		end)

		kit.it("pacotes com os valores e preços da diretriz", function()
			local expected = {
				{ 5000, 99 },
				{ 10000, 190 },
				{ 50000, 290 },
				{ 100000, 490 },
				{ 500000, 790 },
				{ 1000000, 1490 },
			}
			for i, pack in CashPacks.LIST do
				kit.eq(pack.amount, expected[i][1])
				kit.eq(pack.robux, expected[i][2])
			end
			kit.eq(#CashPacks.LIST, #expected)
		end)

		kit.it("destaque só quando é mesmo o melhor; empate não destaca", function()
			kit.eq(
				CashPacks.bestValue(function(p)
					return p.robux
				end).id,
				"cash_1m"
			)
			kit.eq(
				CashPacks.bestValue(function(p)
					return p.amount / 100
				end),
				nil
			)
		end)

		kit.it(
			"simulação só no Modo de teste; de verdade só com a chave e na produção",
			function()
				kit.eq(Logic.mode("test", true, false), "sim")
				kit.eq(Logic.mode("dev", true, true), "sim")
				kit.eq(Logic.mode("test", false, false), "off")
				kit.eq(Logic.mode("test", false, true), "off")
				kit.eq(Logic.mode("prod", false, false), "off")
				kit.eq(Logic.mode("prod", true, false), "off")
				kit.eq(Logic.mode("prod", false, true), "live")
			end
		)

		kit.it("bloqueios: fechada, em preparação, já tem, vagas e teto do saldo", function()
			local p: any = ProfileSchema.default(0)
			local max = Ledger.MAX_BALANCE
			kit.eq(Logic.blocked(offer("cash_5k"), p, "sim", max), nil)
			kit.eq(Logic.blocked(offer("cash_5k"), p, "off", max), "off")
			kit.eq(Logic.blocked(offer("cash_5k"), p, "live", max), "off") -- sem produto criado
			kit.eq(Logic.blocked(offer("vip"), p, "sim", max), "soon")
			for _, pack in CashPacks.LIST do -- valem para qualquer nível
				kit.eq(Logic.blocked(offer(pack.id), p, "sim", max), nil, pack.id)
			end
			local gated = table.clone(offer("cash_1m"))
			gated.minSpots = 10
			kit.eq(Logic.blocked(gated, p, "sim", max), "spots")
			p.estate.spots = 10
			kit.eq(Logic.blocked(gated, p, "sim", max), nil)
			p.personal.cash = max
			kit.eq(Logic.blocked(offer("cash_1m"), p, "sim", max), "balance_cap")
			p.estate.passes.expansionI = true
			kit.eq(Logic.blocked(offer("expansionI"), p, "sim", max), "owned")
		end)

		kit.it("histórico não repete compra, tem limite e é validado no perfil", function()
			local p: any = ProfileSchema.default(0)
			for n = 1, Premium.HISTORY_MAX + 5 do
				for _ = 1, 2 do
					Logic.record(
						p,
						{ id = `c{n}`, o = "cash_5k", a = 5000, r = 19, t = n, s = true }
					)
				end
			end
			kit.eq(#p.store.hist, Premium.HISTORY_MAX)
			kit.eq(p.store.hist[#p.store.hist].id, `c{Premium.HISTORY_MAX + 5}`)
			kit.truthy(ProfileSchema.validate(p), "perfil com histórico é válido")
			p.store.hist[1].r = "x"
			kit.falsy(ProfileSchema.validate(p), "histórico corrompido é recusado")
		end)

		kit.it("toda oferta e aba tem texto nas duas línguas", function()
			for _, lang in { "pt-br", "en" } do
				local T = Strings.TABLES[lang]
				for _, tab in Premium.TABS do
					kit.truthy(T["premium.tab." .. tab.id], tab.id)
				end
				for _, o in Premium.OFFERS do
					local name = if o.pass then `pass.{o.pass}.name` else `premium.{o.id}.name`
					kit.truthy(T[name], name)
					if not o.amount then
						local desc = if o.pass then `pass.{o.pass}.desc` else `premium.{o.id}.desc`
						kit.truthy(T[desc], desc)
					end
				end
				for _, err in { "off", "soon", "owned", "spots", "balance_cap" } do
					kit.truthy(T["notify.premium." .. err], err)
				end
			end
		end)
	end)
end
