--!strict
--[[
	Sounds: efeitos sonoros, ambientes e animações por chave.

	Cada chave tem um `id` da Creator Store (0 = ainda não escolhido) e um
	`fallback` embutido do Roblox, então o jogo nunca fica mudo nem quebra
	enquanto a thread do PC escolhe os áudios (docs/qa/ROTEIRO_ASSETS.md).
	Ao trocar um id, anote também autor e data no comentário da linha.

	ANIMATIONS: o Roblox só toca animação do dono da experiência ou do próprio
	Roblox. Ids 0 usam o comportamento atual (braços posicionados por código).
	Módulo PURO.
]]

export type Sound = {
	id: number,
	fallback: string?, -- som embutido (rbxasset://sounds/...)
	volume: number,
	speed: number?,
	loop: boolean?,
	group: "Sfx" | "Ambient",
	gap: number?, -- intervalo mínimo entre dois toques, em segundos
	offset: number?, -- começa a tocar deste ponto (corta silêncio inicial)
}

local Sounds = {}

local PING = "rbxasset://sounds/electronicpingshort.wav"
local SWITCH = "rbxasset://sounds/switch.wav"
local SWOOSH = "rbxasset://sounds/swoosh.wav"
local CLICK = "rbxasset://sounds/clickfast.wav"

local function sfx(
	id: number,
	fallback: string?,
	volume: number,
	speed: number?,
	gap: number?
): Sound
	return { id = id, fallback = fallback, volume = volume, speed = speed, group = "Sfx", gap = gap }
end

local function amb(id: number, volume: number): Sound
	return { id = id, volume = volume, loop = true, group = "Ambient" }
end

-- Volumes acertados pelo pico medido no Studio (PlaybackLoudness, 28/12/2026);
-- o bipe é gravado muito baixo e fica no volume máximo (1).
Sounds.LIST = table.freeze({
	-- Loja (prioridade A).
	sale = sfx(9113728049, SWITCH, 0.35, 1, 0.35), -- Pro Sound Effects, 28/12/2026
	scan = sfx(9118777142, PING, 3, 1, 0.12), -- Pro Sound Effects, 28/12/2026
	money = sfx(1169806635, PING, 0.15, 1, 0.5), -- Everyedit, 28/12/2026
	doorSlide = sfx(4496280365, SWOOSH, 0.25, 1.6, 0.4), -- Pixelated_MC, 28/12/2026
	shutter = sfx(121979367830736, SWOOSH, 0.15, 1, 1), -- n2_ip, 28/12/2026
	boxPick = sfx(9113578540, SWITCH, 0.9, 1, 0.2), -- Pro Sound Effects, 28/12/2026
	boxDrop = sfx(9113579415, SWITCH, 0.25, 1, 0.2), -- Pro Sound Effects, 28/12/2026
	-- Interface.
	click = sfx(15675059323, CLICK, 0.12, 1, 0.06), -- Roblox, 28/12/2026
	open = sfx(97861038165143, SWOOSH, 0.35, 1, 0.15), -- AmbientSorcery, 28/12/2026
	error = sfx(92746228622205, PING, 0.45, 1, 0.4), -- sfxmint, CC0, 28/12/2026
	notify = sfx(9113866991, PING, 0.2, 1, 0.4), -- Pro Sound Effects, 29/12/2026 (não ouvido; roteiro 0bl)
	levelUp = sfx(112485797063762, PING, 0.8, 1, 1), -- SodaBreadle, 28/12/2026
	place = sfx(136839407049381, SWITCH, 0.35, 1, 0.08), -- Tycoon Creator Community, 28/12/2026
	sell = sfx(9113728049, SWITCH, 0.35, 1.15, 0.08), -- Pro Sound Effects, 28/12/2026
	-- Veículos.
	engine = sfx(80317022777602, nil, 0.3), -- Roblox Resources, 28/12/2026
	brake = sfx(100629505985705, nil, 0.15), -- easports121212, 28/12/2026
	reverse = sfx(5471337533, nil, 0.25), -- Andrewdude302, 28/12/2026
	-- Segmentos.
	fry = sfx(6377822658, nil, 0.25, nil, 3), -- SPF_SP, 28/12/2026
	blend = sfx(365965609, nil, 0.25, nil, 3), -- Roblox, 28/12/2026
	espresso = sfx(9119625937, nil, 0.2, nil, 6), -- Pro Sound Effects, 29/12/2026 (10 s, cortado em 6 s; não ouvido)
	-- Produto caindo na saída da máquina: o mesmo áudio de caixa pousando, mais agudo.
	vendDrop = sfx(9113579415, SWITCH, 0.2, 1.5, 0.3), -- Pro Sound Effects, 28/12/2026
	popcorn = sfx(100428402717954, nil, 0.15, nil, 3), -- mar_Winters, 28/12/2026
	gym = sfx(9119562986, nil, 0.25, nil, 3), -- Pro Sound Effects, 28/12/2026
	bell = sfx(138704534210583, PING, 0.25, 1, 2), -- AleksiakPolice, 28/12/2026
	wrench = sfx(9118047756, nil, 0.25, nil, 3), -- Pro Sound Effects, 28/12/2026
	scoop = { -- Pro Sound Effects, 29/12/2026 (não ouvido; começo cortado)
		id = 9125610697,
		volume = 0.3,
		group = "Sfx",
		gap = 3,
		offset = 0.6,
	},
	-- Laços presos a decorações (3D, só perto da câmera).
	water = { id = 9120557306, volume = 0.25, loop = true, group = "Ambient" }, -- Pro Sound Effects, 29/12/2026 (36 s; não ouvido)
	creak = { id = 9118714001, volume = 0.15, loop = true, group = "Ambient" }, -- Pro Sound Effects, 29/12/2026 (13 s; não ouvido)
	-- Ambientes em laço (sem fallback: ficam em silêncio até ter id).
	ambStore = amb(9112820612, 0.1), -- Pro Sound Effects, 29/12/2026 (laço 36 s; não ouvido)
	ambCity = amb(131711504982362, 0.1), -- oscar556612, 28/12/2026
	ambNight = amb(126624963956068, 0.05), -- zatupokpupok221, 28/12/2026
	-- Praça enfeitada durante um evento (ainda sem áudio escolhido).
	-- Praça em dia de evento: gente e passos ao longe (o mesmo laço da loja, que
	-- nunca toca junto: um é dentro, o outro fora).
	ambEvent = amb(9112820612, 0.14), -- Pro Sound Effects, 29/12/2026 (36 s; não ouvido)
} :: { [string]: Sound })

-- Aviso do servidor → som. O que não está aqui toca "notify".
Sounds.NOTIFY = table.freeze({
	["notify.shop.levelUp"] = "levelUp",
	["notify.mission.done"] = "levelUp",
	["notify.mission.many"] = "levelUp",
	["notify.code.ok"] = "money",
	["notify.loan.taken"] = "money",
	["notify.dealer.sold"] = "money",
	["notify.noFunds"] = "error",
	["notify.carry.far"] = "error",
	["notify.build.blocked"] = "error",
	["notify.code.invalid"] = "error",
	["notify.noTerritory"] = "error",
	["notify.vehicle.notAtDock"] = "error",
	["notify.vehicle.notAtDC"] = "error",
	["notify.vehicle.full"] = "error",
	["notify.staff.blocked.stocker"] = "error",
	["notify.staff.blocked.restocker"] = "error",
	["notify.staff.blocked.cleaner"] = "error",
	["notify.staff.blocked.cashier"] = "error",
	["notify.carry.took"] = "boxPick",
	["notify.carry.stored"] = "boxDrop",
	["notify.shop.stocked"] = "boxDrop",
	["notify.shop.restocked"] = "boxDrop",
	["notify.vehicle.loaded"] = "boxDrop",
	["notify.vehicle.unloaded"] = "shutter",
	["notify.supply.delivered"] = "shutter",
	["notify.parcelBought"] = "place",
	["notify.floorBought"] = "place",
	["notify.fleet.bought"] = "place",
} :: { [string]: string })

-- Animações dos NPCs. idle/walk são do Roblox (pacote R15 padrão).
Sounds.ANIMATIONS = table.freeze({
	idle = 507766666,
	walk = 507777826,
	carry = 0,
	stock = 0,
	scan = 0,
	sit = 2506281703, -- Roblox, R15 padrão (Animate): sentar
	cook = 0,
	gym = 0,
	cheer = 507770677, -- Roblox, R15 padrão (emote /e cheer)
	wave = 507770239, -- Roblox, R15 padrão (emote /e wave): tchau ao sair satisfeito
} :: { [string]: number })

-- Canal de volume de cada som (tela de Ajustes). O resto dos efeitos é "sfx".
local CHANNEL: { [string]: string } = {
	click = "ui",
	open = "ui",
	error = "ui",
	notify = "ui",
	levelUp = "ui",
	engine = "vehicle",
	brake = "vehicle",
	reverse = "vehicle",
}

function Sounds.channel(key: string): string
	local s = Sounds.LIST[key]
	return CHANNEL[key] or (if s and s.group == "Ambient" then "ambient" else "sfx")
end

function Sounds.get(key: string): Sound?
	return Sounds.LIST[key]
end

-- Endereço que o cliente toca: o id escolhido, senão o fallback embutido.
function Sounds.source(key: string): string?
	local s = Sounds.LIST[key]
	if not s then
		return nil
	end
	if s.id > 0 then
		return `rbxassetid://{s.id}`
	end
	return s.fallback
end

return Sounds
