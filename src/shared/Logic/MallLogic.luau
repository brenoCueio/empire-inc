--!strict
--[[
	MallLogic: unidades alugadas a lojistas fictícios (shopping), puro.

	Cada contrato define lojista, nome na placa, segmento, área (células),
	prazo, aluguel por minuto e participação (pontos-base) sobre o faturamento
	do lojista. O dono recebe SÓ aluguel + participação, nunca o faturamento
	inteiro do lojista. Valores inteiros; frações acumulam em `acc`.

	mall = { contracts = { [pid] = Contract }, seq }
]]

local MallLogic = {}

MallLogic.RENT_PER_CELL = 2 -- $ por minuto por célula de área
MallLogic.TENANT_SALES_PER_CELL = 9 -- faturamento do lojista, $ por minuto por célula
MallLogic.SHARE_BP = { 300, 500, 800 } -- 3%, 5%, 8%
MallLogic.TERM_MINUTES = { 60, 120, 240 }
MallLogic.MAX_NAME = 24

-- Lojistas fictícios (nomes inventados) com segmento.
MallLogic.TENANTS = table.freeze({
	{ key = "lumina", name = "Lumina Modas", segment = "fashion" },
	{ key = "pixelpro", name = "PixelPro Eletrônicos", segment = "electronics" },
	{ key = "doceria", name = "Doceria Brisa", segment = "food" },
	{ key = "pagina", name = "Página Viva Livros", segment = "books" },
	{ key = "passo", name = "Passo Leve Calçados", segment = "shoes" },
	{ key = "orbita", name = "Órbita Games", segment = "toys" },
	{ key = "aurora", name = "Aurora Joias", segment = "jewelry" },
	{ key = "verdejo", name = "Verdejo Plantas", segment = "home" },
	{ key = "otica", name = "Ótica Nítida", segment = "services" },
	{ key = "sabor", name = "Sabor de Quintal", segment = "food" },
})

-- Empresas fictícias que alugam salas de escritório (Store.OFFICE_UNITS).
MallLogic.OFFICE_TENANTS = table.freeze({
	{ key = "contabil", name = "Contábil Três Rios", segment = "office" },
	{ key = "traco", name = "Traço Fino Arquitetura", segment = "office" },
	{ key = "bitforte", name = "BitForte Sistemas", segment = "office" },
	{ key = "viamar", name = "Viamar Turismo", segment = "office" },
	{ key = "clarear", name = "Clarear Publicidade", segment = "office" },
	{ key = "norteseg", name = "NorteSeg Corretora", segment = "office" },
	{ key = "aprumo", name = "Aprumo Engenharia", segment = "office" },
	{ key = "letraviva", name = "Letra Viva Traduções", segment = "office" },
})

export type Contract = {
	tenant: string,
	name: string,
	segment: string,
	area: number,
	rent: number, -- $ por minuto
	shareBp: number,
	ends: number, -- os.time() do fim
	acc: number, -- frações de $ ainda não pagas
	sales: number, -- faturamento do lojista no contrato (relatório)
}
export type Mall = { contracts: { [string]: Contract }, seq: number }

function MallLogic.new(): Mall
	return { contracts = {}, seq = 0 }
end

-- Propostas determinísticas para uma unidade (mesma unidade + seq = mesmas).
-- comfort (0..1, áreas comuns): lojista paga de 90% a 110% do aluguel base.
-- office: sala de escritório, que só recebe empresas; lojas só recebem lojistas.
function MallLogic.offers(
	mall: Mall,
	pid: string,
	area: number,
	comfort: number?,
	office: boolean?
): { any }
	local list: { any } = if office then MallLogic.OFFICE_TENANTS else MallLogic.TENANTS
	local rentK = 0.9 + 0.2 * math.clamp(comfort or 0.5, 0, 1)
	local used: { [string]: boolean } = {}
	for _, c in mall.contracts do
		used[c.tenant] = true
	end
	local h = mall.seq
	for i = 1, #pid do
		h = (h * 31 + string.byte(pid, i)) % 1_000_003
	end
	local out = {}
	local n = #list
	for k = 0, n - 1 do
		local t = list[1 + (h + k * 7) % n]
		if not used[t.key] and #out < 3 then
			local tier = 1 + (h + k) % 3
			table.insert(out, {
				tenant = t.key,
				name = t.name,
				segment = t.segment,
				area = area,
				rent = math.max(1, math.floor(area * MallLogic.RENT_PER_CELL * rentK + 0.5)),
				shareBp = MallLogic.SHARE_BP[tier],
				minutes = MallLogic.TERM_MINUTES[tier],
			})
		end
	end
	return out
end

function MallLogic.sign(mall: Mall, pid: string, offer: any, now: number): (boolean, string?)
	if mall.contracts[pid] then
		return false, "occupied"
	end
	for _, c in mall.contracts do
		if c.tenant == offer.tenant then
			return false, "tenant_busy"
		end
	end
	mall.seq += 1
	mall.contracts[pid] = {
		tenant = offer.tenant,
		name = offer.name,
		segment = offer.segment,
		area = offer.area,
		rent = offer.rent,
		shareBp = offer.shareBp,
		ends = now + offer.minutes * 60,
		acc = 0,
		sales = 0,
	}
	return true, nil
end

function MallLogic.rename(mall: Mall, pid: string, name: string): boolean
	local c = mall.contracts[pid]
	if not c or type(name) ~= "string" then
		return false
	end
	local clean = string.gsub(name, "[%c]", "")
	if #clean < 2 or #clean > MallLogic.MAX_NAME then
		return false
	end
	c.name = clean
	return true
end

function MallLogic.close(mall: Mall, pid: string): boolean
	if mall.contracts[pid] then
		mall.contracts[pid] = nil
		mall.seq += 1
		return true
	end
	return false
end

-- Avança dt segundos. units: unidades que ainda existem na planta.
-- traffic: 0..1 (movimento do complexo). Devolve o que o dono recebe agora
-- (inteiro), o faturamento simulado dos lojistas e os contratos que venceram
-- ou perderam a unidade.
function MallLogic.tick(
	mall: Mall,
	units: { [string]: boolean },
	traffic: number,
	dt: number,
	now: number,
	comfort: number?,
	off: { [string]: boolean }? -- unidades sem acesso: contrato fica, sem venda nem aluguel
): (number, number, { string })
	-- Áreas comuns boas trazem mais movimento: 80% a 120% das vendas.
	local salesK = 0.8 + 0.4 * math.clamp(comfort or 0.5, 0, 1)
	local pay, tenantSales = 0, 0
	local ended = {}
	for pid, c in mall.contracts do
		if not units[pid] or now >= c.ends then
			table.insert(ended, pid)
			continue
		end
		if off and off[pid] then
			continue
		end
		local sales = c.area * MallLogic.TENANT_SALES_PER_CELL * (0.5 + traffic) * salesK * dt / 60
		c.sales += sales
		tenantSales += sales
		c.acc += c.rent * dt / 60 + sales * c.shareBp / 10000
		local whole = math.floor(c.acc)
		if whole > 0 then
			c.acc -= whole
			pay += whole
		end
	end
	table.sort(ended)
	for _, pid in ended do
		mall.contracts[pid] = nil
	end
	return pay, tenantSales, ended
end

-- Diretório: unidades ocupadas, por nome.
function MallLogic.directory(mall: Mall): { { pid: string, name: string, segment: string } }
	local out = {}
	for pid, c in mall.contracts do
		table.insert(out, { pid = pid, name = c.name, segment = c.segment })
	end
	table.sort(out, function(a, b)
		return a.name < b.name
	end)
	return out
end

--[[
	Áreas comuns (fila 21): bancos, lixeiras, plantas, água, banheiro e
	totem. Para n unidades (lojas e quiosques) o shopping precisa de:
	assentos ceil(n/2), lixeiras ceil(n/3), plantas ceil(n/2), banheiro 1 a
	partir de 3 unidades, totem 1 a partir de 2 e água (bebedouro, chafariz)
	1 a partir de 4. Conforto = média de min(1, tem/precisa) dos exigidos;
	sem exigência nenhuma, conforto 1. Cada peça comum tem manutenção por
	minuto (custo comum), cobrada do saldo.
]]
MallLogic.COMMON_KINDS = table.freeze({ "seat", "bin", "green", "restroom", "info", "water" })
local UPKEEP: { [string]: number } =
	{ seat = 0, bin = 1, green = 1, restroom = 6, info = 1, water = 3 }
MallLogic.COMMON_UPKEEP = UPKEEP

export type Common = {
	comfort: number,
	missing: { string },
	upkeep: number,
	need: { [string]: number },
}

function MallLogic.need(units: number): { [string]: number }
	local need: { [string]: number } = {
		seat = math.ceil(units / 2),
		bin = math.ceil(units / 3),
		green = math.ceil(units / 2),
		restroom = if units >= 3 then 1 else 0,
		info = if units >= 2 then 1 else 0,
		water = if units >= 4 then 1 else 0,
	}
	return need
end

function MallLogic.common(counts: { [string]: number }, units: number): Common
	local need = MallLogic.need(units)
	local sum, n = 0, 0
	local missing = {}
	local upkeep = 0
	for _, kind in MallLogic.COMMON_KINDS do
		local have = counts[kind] or 0
		upkeep += have * MallLogic.COMMON_UPKEEP[kind]
		if need[kind] > 0 then
			n += 1
			sum += math.min(1, have / need[kind])
			if have < need[kind] then
				table.insert(missing, kind)
			end
		end
	end
	return {
		comfort = if n > 0 then sum / n else 1,
		missing = missing,
		upkeep = upkeep,
		need = need,
	}
end

function MallLogic.isValid(mall: any): boolean
	if type(mall) ~= "table" or type(mall.contracts) ~= "table" or type(mall.seq) ~= "number" then
		return false
	end
	for pid, c in mall.contracts do
		if
			type(pid) ~= "string"
			or type(c) ~= "table"
			or type(c.tenant) ~= "string"
			or type(c.name) ~= "string"
			or type(c.rent) ~= "number"
			or type(c.shareBp) ~= "number"
			or type(c.ends) ~= "number"
			or type(c.acc) ~= "number"
			or type(c.area) ~= "number"
		then
			return false
		end
	end
	return true
end

return MallLogic
