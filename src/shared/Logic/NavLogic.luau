--!strict
--[[
	NavLogic: regras puras da navegação dos clientes e funcionários.

	Revisão da rodada 15:40 (clientes e funcionários travados desde as
	primeiras versões). As causas encontradas no código:

	1. Espera com prazo fixo: o servidor dava 20 s para o cliente chegar à
	   prateleira ou ao caixa. No shopping o trajeto passa disso, e quem ainda
	   andava normalmente desistia "longe do caixa". Agora um vigia só encerra
	   a espera quando o boneco PAROU de avançar (holdVerdict).
	2. Ponto de uso dentro de um objeto (prateleira encostada, fila que cai
	   numa gôndola, caixa vizinho): o PathfindingService não acha caminho até
	   um ponto ocupado e o cliente desistia na hora. Agora tenta pontos livres
	   em volta antes de desistir (around).
	3. Replanejamento com folga MAIOR depois de travar: em corredor de uma
	   célula (4 studs) a folga 2,6-3 nunca cabe, então todo replanejamento
	   falhava. Agora replaneja com folga menor e recua um passo antes.
	4. Todos no mesmo ponto: porta, prateleira e lugar da fila eram um ponto
	   só para todo mundo (amontoado na entrada, NPCs sobrepostos). Agora cada
	   um tem um deslocamento fixo pelo número (lateral).
	5. Filas de caixas vizinhos ocupando a mesma faixa: o excesso da fila ia
	   para o lado e entrava na fila do caixa ao lado (queueSlot).

	Também conta quem entrou, comprou e desistiu, com o motivo (Report).
	Módulo PURO: roda no Lune.
]]

local NavLogic = {}

-- Sorteio fixo por número (0 <= v < 1), sem Random: igual no servidor e nos testes.
function NavLogic.hash(id: number, k: number): number
	local v = math.sin(id * 12.9898 + k * 78.233) * 43758.5453
	return v - math.floor(v)
end

-- Deslocamento lateral fixo do NPC `id`: uma de `slots` posições espalhadas
-- em [-half, half]. Dois NPCs seguidos nunca caem na mesma posição.
function NavLogic.lateral(id: number, half: number, slots: number): number
	if slots <= 1 or half <= 0 then
		return 0
	end
	local k = id % slots
	return -half + k * (2 * half / (slots - 1))
end

export type Spot = { x: number, z: number }

-- Pontos livres candidatos em volta de (x, z), em anéis de raio `radii`, 8
-- direções cada, começando pelo lado de onde o NPC vem (px, pz).
function NavLogic.around(
	x: number,
	z: number,
	radii: { number },
	px: number?,
	pz: number?
): { Spot }
	local base = 0
	if px and pz then
		local dx, dz = px - x, pz - z
		if dx * dx + dz * dz > 0.01 then
			base = math.atan2(dz, dx)
		end
	end
	-- Ordem: de frente para quem vem, depois abrindo para os lados, por último atrás.
	local order = { 0, 1, -1, 2, -2, 3, -3, 4 }
	local out = {}
	for _, r in radii do
		for _, k in order do
			local a = base + k * math.pi / 4
			table.insert(out, { x = x + math.cos(a) * r, z = z + math.sin(a) * r })
		end
	end
	return out
end

export type HoldConfig = {
	stall: number, -- segundos parado antes de encerrar a espera
	cap: number, -- teto absoluto da espera
}

NavLogic.HOLD = { stall = 10, cap = 150 } :: HoldConfig

-- Vigia da espera (prateleira, caixa). "wait" enquanto o boneco anda e
-- avança; "release" quando chegou, parou de avançar ou passou do teto.
function NavLogic.holdVerdict(
	walking: boolean,
	stalled: number,
	elapsed: number,
	cfg: HoldConfig?
): string
	local c = cfg or NavLogic.HOLD
	if not walking then
		return "release"
	end
	if stalled >= c.stall or elapsed >= c.cap then
		return "release"
	end
	return "wait"
end

-- Motivo da desistência no caixa: bloqueado (sem caminho), parado no meio
-- do caminho ou perto mas fora do balcão.
function NavLogic.checkoutCause(reached: boolean?, walking: boolean): string
	if reached == false then
		return "blockedCheckout"
	end
	if walking then
		return "stuckCheckout"
	end
	return "farCheckout"
end

-- Lugar na fila do caixa: `row` (1 = logo atrás de quem paga) e
-- deslocamento lateral em studs. Teste de 30 min: com fila de 6 em linha
-- reta, os últimos entravam na gôndola da frente e travavam ("caixa
-- travado"). Agora a fila tem no máximo `depth` lugares em linha e o resto
-- espera em colunas dos lados, dentro da largura do próprio caixa
-- (`half` studs para cada lado), sem invadir o vizinho.
function NavLogic.queueSlot(behind: number, depth: number, half: number): (number, number)
	if behind <= depth then
		return behind, 0
	end
	local extra = behind - depth
	local maxK = math.max(0, math.floor(half / 2.2)) * 2
	local k = math.min(math.ceil(extra / depth), maxK)
	if k == 0 then
		return depth, 0
	end
	local row = 1 + (extra - 1) % depth
	return row, (if k % 2 == 1 then 1 else -1) * 2.2 * math.ceil(k / 2)
end

-- Motivos de desistência causados por defeito técnico (caminho), não pela
-- decisão do cliente (preço, fila cheia, falta de produto).
NavLogic.TECHNICAL = {
	blocked = true,
	blockedShelf = true,
	blockedCheckout = true,
	stuckCheckout = true,
	farCheckout = true,
} :: { [string]: boolean }

export type Report = {
	since: number,
	entered: number,
	bought: number,
	left: { [string]: number },
}

function NavLogic.newReport(now: number): Report
	return { since = now, entered = 0, bought = 0, left = {} }
end

function NavLogic.noteLeft(report: Report, cause: string?)
	local c = cause or "other"
	report.left[c] = (report.left[c] or 0) + 1
end

-- Totais: desistências e quantas foram por defeito técnico.
function NavLogic.totals(report: Report): (number, number)
	local all, technical = 0, 0
	for cause, n in report.left do
		all += n
		if NavLogic.TECHNICAL[cause] then
			technical += n
		end
	end
	return all, technical
end

-- Uma linha para o medidor e a barra de comandos:
-- "12 min: entraram=40 compraram=31 desistiram=7 (técnicas=1) | queueFull=4 ..."
function NavLogic.format(report: Report, now: number): string
	local all, technical = NavLogic.totals(report)
	local causes: { { cause: string, n: number } } = {}
	for cause, n in report.left do
		table.insert(causes, { cause = cause, n = n })
	end
	table.sort(
		causes,
		function(a: { cause: string, n: number }, b: { cause: string, n: number }): boolean
			if a.n ~= b.n then
				return a.n > b.n
			end
			return a.cause < b.cause
		end
	)
	local parts = {}
	for _, pair in causes do
		table.insert(parts, `{pair.cause}={pair.n}`)
	end
	return string.format(
		"%d min: entraram=%d compraram=%d desistiram=%d (técnicas=%d) | %s",
		math.floor((now - report.since) / 60),
		report.entered,
		report.bought,
		all,
		technical,
		if #parts > 0 then table.concat(parts, " ") else "-"
	)
end

return NavLogic
