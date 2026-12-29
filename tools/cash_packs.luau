--!nocheck
-- Gera docs/CASH_PACKS.md: impacto dos pacotes fixos na curva das vagas.
--   lune run tools/cash_packs.luau
local fs = require("@lune/fs")
local S = require("../src/shared/Logic/ProgressionSim")
local Packs = require("../src/shared/Config/CashPacks")

local DAYS = 730
local prices = S.designPrices(S.PROFILES.free1h, { 1000, 2000, 5000 })
local free = S.PROFILES.free1h

-- Igual a ProgressionSim.run, com dinheiro comprado em dias marcados.
local function run(profile, buys)
	local dayOf, spotsOn = {}, {}
	local spots, savings, played = 0, S.START_SAVINGS, 0
	for day = 1, DAYS do
		savings += buys(day)
		for _ = 1, profile.hoursPerDay * 60 do
			while spots < #prices and savings >= prices[spots + 1] do
				savings -= prices[spots + 1]
				spots += 1
				dayOf[spots] = day
			end
			savings += S.savingsPerHour(profile, spots, played) / 60
			played += 1 / 60
		end
		spotsOn[day] = spots
	end
	return { dayOf = dayOf, spots = spotsOn }
end

local function money(v)
	local s = tostring(math.floor(v + 0.5)):reverse():gsub("(%d%d%d)", "%1."):reverse()
	return "$" .. (string.gsub(s, "^%.", ""))
end
local function pct(v)
	return (string.gsub(string.format("%.1f", v), "%.", ","))
end

local base = run(free, function()
	return 0
end)
-- Conferência: sem compra, o mesmo resultado do simulador aprovado.
local ref = S.run(free, prices, DAYS)
for n = 1, 40 do
	assert(math.abs(base.dayOf[n] - ref.dayOf[n]) <= 1, `vaga {n} difere do ProgressionSim`)
end

local out = {
	"# Pacotes de dinheiro: impacto na economia (gerado por tools/cash_packs.luau)",
	"",
	"Regra oficial do Breno (2026-12-29): valores fixos, iguais para todos, preços ajustáveis em Config/CashPacks. **Nada está ativo**: os produtos não existem no Roblox e a compra é só simulada na TESTE.",
	"",
	"Base: curva proposta das vagas (docs/PARKING_CURVE.md), jogador grátis de 1 h/dia. Pior caso para o equilíbrio: tudo o que é comprado vai para vagas. Os números são do modelo, não de jogadores reais.",
	"",
	"## Quantas horas de jogo cada pacote vale",
	"",
	"No ritmo de ganho daquele dia, sem contar que a compra também acelera o ganho.",
	"",
	"| Pacote | Robux | $ por Robux | No 1º dia | No 30º dia | No 180º dia |",
	"|---|---|---|---|---|---|",
}
local at = { 1, 30, 180 }
for _, p in Packs.LIST do
	local cells = {}
	for _, day in at do
		local perHour = S.savingsPerHour(free, base.spots[day], day)
		table.insert(cells, `{pct(p.amount / perHour)} h`)
	end
	table.insert(
		out,
		`| {money(p.amount)} | {p.robux} | {money(p.amount / p.robux)} | {table.concat(cells, " | ")} |`
	)
end

table.insert(out, "")
table.insert(out, "## Vagas de quem compra no 1º dia")
table.insert(out, "")
table.insert(
	out,
	"| Compra | 1º dia | 1ª semana | 1º mês | 3º mês | 6º mês | 40ª vaga no dia |"
)
table.insert(out, "|---|---|---|---|---|---|---|")
local function row(name, r)
	local d = r.spots
	table.insert(
		out,
		`| {name} | {d[1]} | {d[7]} | {d[30]} | {d[90]} | {d[180]} | {r.dayOf[40] or "mais de 2 anos"} |`
	)
end
row("Nada", base)
for _, p in Packs.LIST do
	row(
		`{money(p.amount)}, uma vez`,
		run(free, function(day)
			return if day == 1 then p.amount else 0
		end)
	)
end
local vip = S.PROFILES.boost1h
row(
	"Multiplicadores (+60%), sem pacote",
	run(vip, function()
		return 0
	end)
)
for _, n in { 5, 10, 20 } do
	row(
		`$1.000.000, {n} vezes no 1º dia ({money(1490 * n):sub(2)} Robux)`,
		run(free, function(day)
			return if day == 1 then 1e6 * n else 0
		end)
	)
end
row(
	"$50.000 toda semana",
	run(free, function(day)
		return if day % 7 == 1 then 50000 else 0
	end)
)
row(
	"$1.000.000 todo mês",
	run(free, function(day)
		return if day % 30 == 1 then 1e6 else 0
	end)
)

local total = 0
for _, v in prices do
	total += v
end
local to38 = total - prices[39] - prices[40]
table.insert(out, "")
table.insert(
	out,
	`As 38 primeiras vagas custam {money(to38)} no total; a 39ª, {money(prices[39])}; a 40ª, {money(
		prices[40]
	)}.`
)
table.insert(out, "")
fs.writeFile("docs/CASH_PACKS.md", table.concat(out, "\n"))
print(table.concat(out, "\n"))
