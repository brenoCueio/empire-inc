--!strict
--[[
	StaffLogic: candidatos e equipe (13.1 do prompt mestre), puro.

	Cada função tem 3 candidatos por vez, gerados pelo número de contratações
	já feitas (shop.staffSeq): o mesmo perfil vê sempre os mesmos e, depois
	de contratar, aparecem outros. Cada candidato tem nome fictício,
	habilidade (1 a 3), velocidade (% do tempo-base da função) e salário por
	minuto, calculado da velocidade: mais rápido custa mais, sem surpresa.

	shop.crew[role] = { { n = nome, k = habilidade, v = velocidade, w = salário } }
	e #shop.crew[role] == shop.staff[role] (contagem antiga continua valendo).
]]

local StaffLogic = {}

export type Member = { n: string, k: number, v: number, w: number }

StaffLogic.FIRST = table.freeze({
	"Ana",
	"Bruno",
	"Carla",
	"Diego",
	"Elisa",
	"Fábio",
	"Gabi",
	"Hugo",
	"Iara",
	"João",
	"Kátia",
	"Luan",
	"Marta",
	"Nilo",
	"Olga",
	"Paulo",
	"Rita",
	"Sami",
	"Tais",
	"Vítor",
})
StaffLogic.LAST = table.freeze({
	"Alves",
	"Brito",
	"Campos",
	"Dias",
	"Esteves",
	"Farias",
	"Gomes",
	"Lima",
	"Moura",
	"Nunes",
	"Prado",
	"Rocha",
	"Souza",
	"Teles",
})
-- Habilidade -> velocidade (% do tempo-base; 125 = faz em 80% do tempo).
StaffLogic.SPEED = table.freeze({ 85, 100, 125 })

local function hash(a: number, b: number): number
	return (a * 2654435761 + b * 40503 + 12345) % 2147483647
end

-- Salário de um membro: base da função × velocidade, arredondado, mínimo 1.
function StaffLogic.salaryFor(base: number, speed: number): number
	return math.max(1, math.floor(base * speed / 100 + 0.5))
end

-- Três candidatos da função para a vez `seq` (um de cada habilidade, em
-- ordem: iniciante, experiente, veterano).
-- `taken`: nomes já na equipe (de qualquer função). Candidato nunca repete
-- quem já foi contratado nem outro candidato da mesma lista.
function StaffLogic.candidates(
	role: string,
	base: number,
	seq: number,
	taken: { [string]: boolean }?
): { Member }
	local roleSeed = 0
	for i = 1, #role do
		roleSeed += string.byte(role, i) * i
	end
	local out = {}
	local used: { [string]: boolean } = {}
	for skill = 1, 3 do
		local name = ""
		for attempt = 0, 40 do
			local h = hash(seq + 1 + attempt * 1009, roleSeed * 7 + skill)
			local first = StaffLogic.FIRST[1 + h % #StaffLogic.FIRST]
			local last = StaffLogic.LAST[1 + (h // 97) % #StaffLogic.LAST]
			name = `{first} {last}`
			if not used[name] and not (taken and taken[name]) then
				break
			end
		end
		used[name] = true
		local speed = StaffLogic.SPEED[skill]
		table.insert(out, { n = name, k = skill, v = speed, w = StaffLogic.salaryFor(base, speed) })
	end
	return out
end

-- Nomes de toda a equipe da empresa.
function StaffLogic.names(crew: any): { [string]: boolean }
	local out = {}
	for _, list in crew or {} do
		for _, m in list do
			if type(m) == "table" and type(m.n) == "string" then
				out[m.n] = true
			end
		end
	end
	return out
end

-- Completa/acerta a equipe salva para bater com a contagem (perfis antigos
-- só têm a contagem: entram como "experiente", salário de tabela).
function StaffLogic.reconcile(shop: any, roles: { string }, specs: any)
	shop.crew = shop.crew or {}
	for _, role in roles do
		local list = shop.crew[role] or {}
		-- O máximo da função pode ter diminuído: quem sobra sai da folha.
		local count = math.min(shop.staff[role] or 0, specs[role].max or math.huge)
		if (shop.staff[role] or 0) > count then
			shop.staff[role] = count
		end
		while #list > count do
			table.remove(list)
		end
		while #list < count do
			local c = StaffLogic.candidates(
				role,
				specs[role].salary,
				#list,
				StaffLogic.names(shop.crew)
			)[2]
			table.insert(list, c)
		end
		shop.crew[role] = list
	end
end

function StaffLogic.salaryPerMinute(shop: any): number
	local total = 0
	for _, list in shop.crew or {} do
		for _, m in list do
			total += m.w
		end
	end
	return total
end

-- Salários por negócio (Finanças): cada função paga para o negócio em que
-- trabalha (`where[role]`, senão `main`). A soma é salaryPerMinute.
function StaffLogic.salaryByBusiness(
	shop: any,
	where: { [string]: string },
	main: string
): { [string]: number }
	local out: { [string]: number } = {}
	for role, list in shop.crew or {} do
		local who = where[role] or main
		for _, m in list do
			out[who] = (out[who] or 0) + m.w
		end
	end
	return out
end

-- Tempo de uma tarefa para o membro i (velocidade maior = mais rápido).
function StaffLogic.taskSeconds(shop: any, role: string, i: number, base: number): number
	local m = shop.crew and shop.crew[role] and shop.crew[role][i]
	local speed = if m then m.v else 100
	return base * 100 / speed
end

-- Ponto mais perto de `to`. Andar diferente pesa mais que a distância em linha
-- reta: é preciso ir até a escada ou esperar o elevador.
StaffLogic.FLOOR_WEIGHT = 8
function StaffLogic.nearest(spots: { any }, to: any): any?
	local best, bestCost = nil, math.huge
	for _, p in spots do
		local dx, dz = p.X - to.X, p.Z - to.Z
		local cost = math.sqrt(dx * dx + dz * dz) + math.abs(p.Y - to.Y) * StaffLogic.FLOOR_WEIGHT
		if cost < bestCost then
			best, bestCost = p, cost
		end
	end
	return best
end

-- Ritmo de chegada com `n` atendentes (cada um soma `per`). Sem ninguém o
-- negócio segue no ritmo de base: a equipe melhora, nunca é exigência.
function StaffLogic.rate(n: number, per: number): number
	return 1 + math.max(0, n) * per
end

-- Chance de fechar a venda com `n` vendedores, com teto.
function StaffLogic.buyChance(base: number, n: number, bonus: number): number
	return math.min(0.95, base + math.max(0, n) * bonus)
end

-- A função tem onde trabalhar? Sem exigência (caixa, repositor...), sempre.
function StaffLogic.hasWorkplace(role: string, layout: { [string]: any }, needs: any): boolean
	local kinds = needs[role]
	if not kinds then
		return true
	end
	for _, entry in layout do
		if type(entry) == "table" and kinds[entry.i] then
			return true
		end
	end
	return false
end

function StaffLogic.isValidCrew(crew: any): boolean
	if crew == nil then
		return true
	end
	if type(crew) ~= "table" then
		return false
	end
	for role, list in crew do
		if type(role) ~= "string" or type(list) ~= "table" then
			return false
		end
		for _, m in list do
			if
				type(m) ~= "table"
				or type(m.n) ~= "string"
				or type(m.k) ~= "number"
				or type(m.v) ~= "number"
				or type(m.w) ~= "number"
				or m.v <= 0
				or m.w < 0
			then
				return false
			end
		end
	end
	return true
end

return StaffLogic
