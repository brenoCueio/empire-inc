--!nocheck
-- Gera docs/PARKING_CURVE.md com a curva proposta das vagas e o dia em que
-- cada perfil chega a cada vaga (ProgressionSim). Rodar da raiz do repo:
--   lune run tools/parking_curve.luau
local fs = require("@lune/fs")
local S = require("../src/shared/Logic/ProgressionSim")

local REFERENCE = {
	1000,
	2000,
	5000,
	10000,
	18000,
	30000,
	50000,
	80000,
	120000,
	200000,
	350000,
	550000,
	850000,
	1250000,
	2000000,
	3000000,
	4500000,
	7000000,
	10000000,
	15000000,
	25000000,
	40000000,
	60000000,
	90000000,
	150000000,
	230000000,
	350000000,
	500000000,
	750000000,
	1000000000,
	1500000000,
	2500000000,
	4000000000,
	6000000000,
	10000000000,
	15000000000,
	25000000000,
	40000000000,
	65000000000,
	100000000000,
}

local function money(v: number): string
	local s = string.format("%d", math.floor(v + 0.5))
	local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
	if out:sub(1, 1) == "." then
		out = out:sub(2)
	end
	return "$" .. out
end

local function day(d: number?): string
	if not d then
		return "não chega em 2 anos"
	end
	return tostring(d)
end

local prices = S.designPrices(S.PROFILES.free1h, { 1000, 2000, 5000 })
local runs = {}
for key, prof in S.PROFILES do
	runs[key] = S.run(prof, prices, 730)
end

local lines = {
	"# Curva das vagas (proposta, gerada por tools/parking_curve.luau)",
	"",
	"Modelo em src/shared/Logic/ProgressionSim.luau. As vagas 1 a 3 são as do Breno; da 4ª em diante o preço é o que o jogador grátis de 1 h/dia junta até o dia-alvo de cada vaga. Curva aprovada pelo Breno em 2026-12-29; os preços em uso ficam em src/shared/Config/ParkingSpots.luau.",
	"",
	"| Vaga | Clientes | Preço proposto | Referência da diretriz | Dia (15 min/dia) | Dia (1 h/dia) | Dia (4 h/dia) |",
	"|---|---|---|---|---|---|---|",
}
for n = 1, S.MAX_SPOTS do
	table.insert(
		lines,
		`| {n} | {S.capacity(n)} | {money(prices[n])} | {money(REFERENCE[n])} | {day(
			runs.free15.dayOf[n]
		)} | {day(runs.free1h.dayOf[n])} | {day(runs.free4h.dayOf[n])} |`
	)
end
table.insert(lines, "")
table.insert(lines, "## Vagas ao fim de cada período")
table.insert(lines, "")
table.insert(
	lines,
	"| Perfil | 1º dia | 1ª semana | 2ª semana | 1º mês | 2º mês | 3º mês | 4º mês | 5º mês | 6º mês | 1 ano | 40ª vaga no dia |"
)
table.insert(lines, "|---|---|---|---|---|---|---|---|---|---|---|---|")
table.insert(
	lines,
	"| Meta (1 h/dia) | 2–4 | 5–8 | 8–12 | 12–18 | 18–24 | 24–29 | 29–33 | 33–36 | 36–38 | 39–40 | longo prazo |"
)
for _, key in { "free15", "casual1h", "free1h", "efficient1h", "vip1h", "boost1h", "free4h" } do
	local r = runs[key]
	local d = r.spotsOnDay
	table.insert(
		lines,
		`| {S.PROFILES[key].name} | {d[1]} | {d[7]} | {d[14]} | {d[30]} | {d[60]} | {d[90]} | {d[120]} | {d[150]} | {d[180]} | {d[365]} | {day(
			r.dayOf[40]
		)} |`
	)
end
table.insert(lines, "")
fs.writeFile("docs/PARKING_CURVE.md", table.concat(lines, "\n"))
print("docs/PARKING_CURVE.md escrito")
