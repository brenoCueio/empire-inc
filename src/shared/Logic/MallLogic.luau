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
function MallLogic.offers(mall: Mall, pid: string, area: number): { any }
	local used: { [string]: boolean } = {}
	for _, c in mall.contracts do
		used[c.tenant] = true
	end
	local h = mall.seq
	for i = 1, #pid do
		h = (h * 31 + string.byte(pid, i)) % 1_000_003
	end
	local out = {}
	local n = #MallLogic.TENANTS
	for k = 0, n - 1 do
		local t = MallLogic.TENANTS[1 + (h + k * 7) % n]
		if not used[t.key] and #out < 3 then
			local tier = 1 + (h + k) % 3
			table.insert(out, {
				tenant = t.key,
				name = t.name,
				segment = t.segment,
				area = area,
				rent = math.max(1, area * MallLogic.RENT_PER_CELL),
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
	now: number
): (number, number, { string })
	local pay, tenantSales = 0, 0
	local ended = {}
	for pid, c in mall.contracts do
		if not units[pid] or now >= c.ends then
			table.insert(ended, pid)
			continue
		end
		local sales = c.area * MallLogic.TENANT_SALES_PER_CELL * (0.5 + traffic) * dt / 60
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
