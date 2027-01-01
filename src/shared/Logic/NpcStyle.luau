--!strict
--[[
	NpcStyle: aparência dos clientes NPC (fila 28), sem Roblox.

	Sorteio determinístico a partir de um número (o id do cliente): a mesma
	pessoa tem sempre o mesmo visual. Cores de pele, roupa, cabelo, chapéu,
	bolsa e proporções do corpo variam; o servidor monta tudo com peças
	próprias (nenhum acessório de terceiros).
]]

local NpcStyle = {}

NpcStyle.SKIN = table.freeze({
	{ 255, 220, 177 },
	{ 234, 184, 146 },
	{ 198, 134, 66 },
	{ 141, 85, 36 },
	{ 90, 56, 37 },
})
NpcStyle.CLOTHES = table.freeze({
	{ 52, 101, 164 },
	{ 204, 62, 62 },
	{ 70, 150, 90 },
	{ 240, 190, 60 },
	{ 120, 80, 160 },
	{ 60, 60, 70 },
	{ 230, 230, 230 },
	{ 255, 140, 170 },
	{ 40, 170, 170 },
	{ 150, 110, 70 },
})
NpcStyle.HAIR = table.freeze({
	{ 30, 24, 20 },
	{ 80, 52, 30 },
	{ 160, 110, 60 },
	{ 230, 200, 130 },
	{ 180, 180, 180 },
	{ 150, 40, 30 },
})
-- 0 careca, 1 curto, 2 comprido, 3 coque
NpcStyle.HAIR_STYLES = 4
-- 0 sem, 1 boné, 2 chapéu de aba
NpcStyle.HATS = 3
-- Idades (fração dos clientes) e cabelo branco dos mais velhos.
NpcStyle.KID_CHANCE = 0.1
NpcStyle.SENIOR_CHANCE = 0.12
NpcStyle.WHITE_HAIR = table.freeze({ 235, 235, 230 })

export type Style = {
	skin: { number },
	shirt: { number },
	pants: { number },
	hairStyle: number,
	hairColor: { number },
	hat: number,
	hatColor: { number },
	bag: boolean,
	height: number,
	width: number,
	-- Acabamento de personagens (rodada 15:40, item 3): idade e óculos.
	age: "adult" | "kid" | "senior",
	glasses: boolean,
}

-- Gerador simples e estável (mesmo resultado no Roblox e nos testes).
local function lcg(seed: number): () -> number
	local state = (seed * 2654435761) % 4294967296
	return function(): number
		state = (state * 1664525 + 1013904223) % 4294967296
		return state / 4294967296
	end
end

local function pick<T>(list: { T }, r: number): T
	return list[1 + math.floor(r * #list) % #list]
end

function NpcStyle.pick(seed: number): Style
	local rand = lcg(seed)
	local shirt = pick(NpcStyle.CLOTHES, rand())
	local pants = pick(NpcStyle.CLOTHES, rand())
	if pants == shirt then
		pants = NpcStyle.CLOTHES[6]
	end
	local style: Style = {
		skin = pick(NpcStyle.SKIN, rand()),
		shirt = shirt,
		pants = pants,
		hairStyle = math.floor(rand() * NpcStyle.HAIR_STYLES),
		hairColor = pick(NpcStyle.HAIR, rand()),
		hat = if rand() < 0.3 then 1 + math.floor(rand() * (NpcStyle.HATS - 1)) else 0,
		hatColor = pick(NpcStyle.CLOTHES, rand()),
		bag = rand() < 0.35,
		height = 0.9 + rand() * 0.2,
		width = 0.9 + rand() * 0.2,
		age = "adult",
		glasses = false,
	}
	-- Sorteios novos no fim: os adultos de antes continuam iguais.
	local age = rand()
	if age < NpcStyle.KID_CHANCE then
		-- Criança: menor, sem bolsa, às vezes de boné.
		style.age = "kid"
		style.height = 0.72 + rand() * 0.08
		style.bag = false
	elseif age < NpcStyle.KID_CHANCE + NpcStyle.SENIOR_CHANCE then
		-- Mais velho: cabelo grisalho ou branco, um pouco mais baixo.
		style.age = "senior"
		style.hairColor = if rand() < 0.5 then NpcStyle.HAIR[5] else NpcStyle.WHITE_HAIR
		style.hairStyle = if style.hairStyle == 2 then 1 else style.hairStyle
		style.height = 0.92 + rand() * 0.06
	end
	style.glasses = rand()
		< (if style.age == "senior" then 0.6 elseif style.age == "kid" then 0.08 else 0.2)
	return style
end

return NpcStyle
