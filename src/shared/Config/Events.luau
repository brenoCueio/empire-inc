--!strict
--[[
	Events: eventos sazonais (V50, P3).

	Cada evento liga e desliga sozinho pela data (mesmo relógio das
	recompensas) e volta todo ano. Outras datas entram pelo painel
	administrativo (LiveLogic). Um evento por vez, para não empilhar avisos.

	Regras do dono:
	- enfeite só na praça pública, nunca no terreno de um jogador;
	- presente e missão nunca pagam diamantes (Rewards.KINDS, EventSpec);
	- o movimento a mais entra no mesmo teto da divulgação.

	Nome e descrição: textos `event.<id>.name` e `event.<id>.desc`.
	Módulo PURO.
]]

local Rewards = if script ~= nil
	then require(script.Parent.Rewards)
	else (require :: any)("./Rewards")

export type Mission = {
	id: string,
	stat: "units" | "sales" | "customers", -- contador da empresa
	target: number, -- quanto fazer durante o evento
	reward: Rewards.Reward,
}
export type Event = {
	id: string,
	icon: string,
	from: string, -- "MM-DD"; `to` menor que `from` vira o ano
	to: string, -- último dia, inclusive
	accent: { number }, -- cor principal (banner, faixa e luzes)
	accent2: { number },
	boost: number, -- % de movimento a mais durante o evento
	gift: Rewards.Reward, -- presente de participação, um por evento
	missions: { Mission },
	hot: { string }, -- produtos em alta: mais procurados pelos clientes
	props: { string }, -- itens do catálogo que enfeitam a praça
	offers: { string }, -- ofertas opcionais da loja premium (ids de Premium)
}

local Events = {}

local function item(id: string, n: number?): Rewards.Reward
	return { kind = "item", id = id, n = n or 1 }
end
local function goods(id: string, boxes: number): Rewards.Reward
	return { kind = "goods", id = id, boxes = boxes }
end
local function boost(pct: number, minutes: number): Rewards.Reward
	return { kind = "boost", pct = pct, minutes = minutes }
end
local function missions(a: Rewards.Reward, b: Rewards.Reward, c: Rewards.Reward): { Mission }
	return {
		{ id = "m1", stat = "customers", target = 40, reward = a },
		{ id = "m2", stat = "units", target = 150, reward = b },
		{ id = "m3", stat = "sales", target = 200, reward = c },
	}
end

Events.MAX_BOOST = 20 -- % (o teto somado continua sendo o da divulgação)
Events.UPCOMING = 3

Events.LIST = table.freeze({
	{
		id = "newyear",
		icon = "🎆",
		from = "12-27",
		to = "01-05",
		accent = { 255, 196, 61 },
		accent2 = { 92, 74, 190 },
		boost = 10,
		gift = item("balloon_bunch", 2),
		missions = missions(goods("soda_can", 2), boost(20, 20), item("disco_ball")),
		hot = { "soda_can", "ice_cream", "cookies" },
		props = { "balloon_bunch", "disco_ball" },
		offers = {},
	},
	{
		id = "carnival",
		icon = "🎭",
		from = "02-05",
		to = "02-17",
		accent = { 230, 60, 150 },
		accent2 = { 60, 200, 160 },
		boost = 15,
		gift = item("balloon_bunch"),
		missions = missions(goods("water_bottle", 2), boost(20, 20), item("jukebox")),
		hot = { "water_bottle", "soda_can", "juice_box" },
		props = { "balloon_bunch", "popcorn_cart" },
		offers = {},
	},
	{
		id = "easter",
		icon = "🐰",
		from = "03-20",
		to = "04-05",
		accent = { 170, 120, 220 },
		accent2 = { 250, 214, 120 },
		boost = 10,
		gift = item("flower_bed", 2),
		missions = missions(goods("cookies", 2), boost(20, 20), item("flower_clock")),
		hot = { "cookies", "juice_box" },
		props = { "flower_bed", "garden_arch" },
		offers = {},
	},
	{
		id = "harvest", -- festa junina
		icon = "🌽",
		from = "06-10",
		to = "06-30",
		accent = { 226, 92, 46 },
		accent2 = { 52, 110, 200 },
		boost = 15,
		gift = item("popcorn_cart"),
		missions = missions(goods("rice_bag", 2), boost(20, 20), item("fire_pit")),
		hot = { "rice_bag", "cookies", "soda_can" },
		props = { "fire_pit", "popcorn_cart" },
		offers = {},
	},
	{
		id = "halloween",
		icon = "🎃",
		from = "10-20",
		to = "10-31",
		accent = { 240, 124, 30 },
		accent2 = { 96, 52, 140 },
		boost = 10,
		gift = item("pumpkin_patch"),
		missions = missions(goods("cookies", 2), boost(20, 20), item("claw_machine")),
		hot = { "cookies", "soda_can" },
		props = { "pumpkin_patch", "fire_pit" },
		offers = {},
	},
	{
		id = "blackfriday",
		icon = "🛍",
		from = "11-20",
		to = "11-30",
		accent = { 40, 40, 48 },
		accent2 = { 255, 196, 61 },
		boost = 20,
		gift = { kind = "delivery", n = 2 } :: Rewards.Reward,
		missions = missions(goods("pasta", 2), boost(25, 20), item("video_wall")),
		hot = { "pasta", "rice_bag", "frozen_pizza" },
		props = { "neon_arrow", "balloon_bunch" },
		offers = {},
	},
	{
		id = "christmas",
		icon = "🎄",
		from = "12-08",
		to = "12-26",
		accent = { 200, 44, 52 },
		accent2 = { 40, 140, 80 },
		boost = 15,
		gift = item("snowman"),
		missions = missions(goods("cookies", 3), boost(20, 20), item("christmas_tree")),
		hot = { "cookies", "juice_box", "ice_cream" },
		props = { "christmas_tree", "gift_pile", "snowman" },
		offers = {},
	},
} :: { Event })

function Events.get(id: any): Event?
	for _, e in Events.LIST do
		if e.id == id then
			return e
		end
	end
	return nil
end

-- Enfeites na praça, em studs a partir do centro (0, 0). Longe da fonte,
-- dos caminhos, dos bancos e do ponto de nascimento.
Events.DECOR = table.freeze({
	postRadius = 52,
	postHeight = 13,
	posts = 8,
	bulbs = 6, -- lâmpadas por vão
	props = table.freeze({ { 33, 33 }, { -33, 33 }, { 33, -33 }, { -33, -33 } }),
	archZ = 64, -- um pórtico de cada lado, sobre o caminho
	archWidth = 24,
	archHeight = 15,
})

return Events
