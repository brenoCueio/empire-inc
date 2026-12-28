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

Sounds.LIST = table.freeze({
	-- Loja (prioridade A).
	sale = sfx(1319346243, SWITCH, 0.35, 1.6, 0.35), -- caixa registradora (id já usado desde a V0.3)
	scan = sfx(0, PING, 0.18, 2.2, 0.12),
	money = sfx(0, PING, 0.2, 1.5, 0.5),
	doorSlide = sfx(0, SWOOSH, 0.25, 0.8, 0.4),
	shutter = sfx(0, SWOOSH, 0.4, 0.45, 1),
	boxPick = sfx(0, SWITCH, 0.3, 0.7, 0.2),
	boxDrop = sfx(0, SWITCH, 0.3, 0.55, 0.2),
	-- Interface.
	click = sfx(0, CLICK, 0.25, 1, 0.06),
	open = sfx(0, SWOOSH, 0.18, 1.3, 0.15),
	error = sfx(0, PING, 0.3, 0.55, 0.4),
	notify = sfx(0, PING, 0.15, 1.1, 0.4),
	levelUp = sfx(0, PING, 0.4, 0.8, 1),
	place = sfx(0, SWITCH, 0.35, 1, 0.08),
	sell = sfx(0, SWITCH, 0.35, 0.7, 0.08),
	-- Veículos.
	engine = sfx(0, nil, 0.3),
	brake = sfx(0, nil, 0.3),
	reverse = sfx(0, nil, 0.25),
	-- Segmentos.
	fry = sfx(0, nil, 0.25, nil, 3),
	blend = sfx(0, nil, 0.25, nil, 3),
	espresso = sfx(0, nil, 0.25, nil, 3),
	popcorn = sfx(0, nil, 0.25, nil, 3),
	gym = sfx(0, nil, 0.25, nil, 3),
	bell = sfx(0, PING, 0.25, 1.8, 2),
	wrench = sfx(0, nil, 0.25, nil, 3),
	-- Ambientes em laço (sem fallback: ficam em silêncio até ter id).
	ambStore = amb(0, 0.12),
	ambCity = amb(0, 0.1),
	ambNight = amb(0, 0.1),
} :: { [string]: Sound })

-- Aviso do servidor → som. O que não está aqui toca "notify".
Sounds.NOTIFY = table.freeze({
	["notify.shop.levelUp"] = "levelUp",
	["notify.mission.done"] = "levelUp",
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
	sit = 0,
	cook = 0,
	gym = 0,
	cheer = 0,
} :: { [string]: number })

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
