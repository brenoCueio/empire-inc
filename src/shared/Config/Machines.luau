--!strict
--[[
	Machines: máquinas que vendem sozinhas. Tudo o que muda de uma para outra
	está aqui; a regra (estoque, fila, pagamento, histórico) é uma só, em
	Logic/MachineLogic, e o modelo fica em Config/VendingKits ou no Catalog.
	Máquina nova = uma linha em LIST + modelo + textos. Módulo PURO.

	kind     máquinas do mesmo tipo dividem a procura (SAME_KIND).
	goods    o que ela aceita: `family` do produto, ou o `id` quando não há.
	slots    quantos produtos diferentes; units = unidades por espaço no nível 1.
	seconds  espera entre pagar e o produto sair, no nível 1.
	pull     clientes por minuto que ela atrai sozinha, no nível 1.
	anim     como o produto sai: "drop" cai, "pour" serve no copo, "roll" rola.
	         No uso pago: "blink" pisca as luzes, "rock" balança, "hoops"
	         arremessa bolas, "flash" dispara o flash, "still" parada.
	play     uso pago por ficha (ver playSpec). Nunca há sorteio: a pessoa paga
	         pelo tempo de uso. A máquina de pelúcia vende a pelúcia escolhida.
	energy   $ por minuto ligada e repair = $ por 100 vendas: só simulação
	         (tools/machine_sim). Nada é cobrado (ver COSTS).
]]

export type Spec = {
	kind: string,
	goods: { [string]: boolean },
	slots: number,
	units: number,
	seconds: number,
	pull: number,
	anim: string,
	sound: string,
	energy: number,
	repair: number,
	play: Play?,
}
-- Uso pago (ficha): sem mercadoria e sem prêmio. price = ficha, tabelada;
-- seats = pessoas ao mesmo tempo; back = usa por trás da peça; seat = lugar
-- onde a pessoa senta (studs a partir do centro da peça, no chão).
export type Play = { price: number, seats: number, back: boolean?, seat: { number }? }
export type Level = { units: number, seconds: number, pull: number, cost: number }

local Machines = {}

local function set(list: string): { [string]: boolean }
	local out = {}
	for id in string.gmatch(list, "[%w_]+") do
		out[id] = true
	end
	return out
end

local SODA = set(
	"soda_can cola guarana cola_soda guarana_soda lemon_soda orange_soda grape_soda passion_soda cherry_soda tubaina cream_soda tamarind_soda yerba_soda lime_soda apple_soda pineapple_soda tonic tonic_water tonic_light ginger_ale ginger_beer"
)
local WATER = set(
	"water_bottle mineral mineral_water sparkling sparkling_water flavored_water glass_water sports_water soda_water_lemon coconut_water coconut_water_can"
)
local JUICE = set(
	"juice_box orange_juice grape_juice apple_juice mango_juice guava_juice passion_juice cashew_juice acerola_juice watermelon_juice tangerine_juice pineapple_mint_juice cranberry_juice sugarcane_juice lemonade iced_tea mate_tea iced_mate juice_box_kids"
)
local ENERGY = set(
	"energy energy_drink energy_drink_zero sports_drink electrolyte_drink protein_water protein_shake cold_brew cold_coffee_can"
)
local SNACKS = set(
	"chips tortilla_chips banana_chips veggie_chips cassava_chips apple_chips coconut_chips pretzels peanuts salted_peanuts nuts_mix crackers rice_snack rice_crackers cookies filled_cookie granola_bar polvilho_biscuit"
)
local CHOCOLATE = set(
	"chocolate chocolate_bar dark_chocolate70 white_chocolate chocolate_wafer_bar wafer wafer_rolls chocolate_almonds chocolate_eggs"
)
local CANDY = set(
	"candy lollipop jelly_beans caramel_candy marshmallow mints fruit_gummies hard_candy coconut_candy peanut_candy"
)
local GUM = set("gum chewing_gum_pack candy hard_candy jelly_beans")
local POPCORN = set("popcorn caramel_popcorn")
local COFFEE = set("espresso cappuccino")
local TOYS = set(
	"yo_yo bubbles soap_bubbles slime toy_car rubik card_game bouncy_ball spinning_top marbles card_trading collectible_cards stickers_book plush dinosaur action_figure water_gun modeling_clay"
)

local function spec(
	kind: string,
	goods: { [string]: boolean },
	slots: number,
	units: number,
	seconds: number,
	pull: number,
	anim: string,
	sound: string,
	energy: number,
	repair: number
): Spec
	return table.freeze({
		kind = kind,
		goods = goods,
		slots = slots,
		units = units,
		seconds = seconds,
		pull = pull,
		anim = anim,
		sound = sound,
		energy = energy,
		repair = repair,
	})
end

local function playSpec(
	kind: string,
	price: number,
	seconds: number,
	pull: number,
	anim: string,
	sound: string,
	energy: number,
	extra: { seats: number?, back: boolean?, seat: { number }? }?
): Spec
	local e = extra or {}
	return table.freeze({
		kind = kind,
		goods = {},
		slots = 0,
		units = 0,
		seconds = seconds,
		pull = pull,
		anim = anim,
		sound = sound,
		energy = energy,
		repair = 20,
		play = { price = price, seats = e.seats or 1, back = e.back, seat = e.seat },
	})
end

local PLUSH = set("plush dinosaur action_figure bouncy_ball toy_car")

-- vending_machine, gumball_machine e popcorn_cart já existiam como decoração:
-- o id e o preço não mudam, então quem comprou ganha a função sem pagar nada.
Machines.LIST = table.freeze({
	vending_machine = spec("soda", SODA, 4, 12, 10, 2.4, "drop", "vendDrop", 0.5, 20),
	vending_water = spec("water", WATER, 4, 12, 10, 2.4, "drop", "vendDrop", 0.5, 20),
	vending_juice = spec("juice", JUICE, 4, 12, 10, 2.2, "drop", "vendDrop", 0.5, 20),
	vending_energy = spec("energy", ENERGY, 4, 12, 10, 2, "drop", "vendDrop", 0.5, 20),
	vending_snacks = spec("snacks", SNACKS, 4, 12, 8, 2.4, "drop", "vendDrop", 0.3, 20),
	vending_chocolate = spec("chocolate", CHOCOLATE, 4, 12, 8, 2.2, "drop", "vendDrop", 0.3, 20),
	vending_candy = spec("candy", CANDY, 4, 12, 8, 2.4, "drop", "vendDrop", 0.3, 20),
	vending_coffee = spec("coffee", COFFEE, 2, 20, 12, 2.8, "pour", "espresso", 0.6, 30),
	gumball_machine = spec("gum", GUM, 1, 48, 5, 1.6, "roll", "vendDrop", 0, 5),
	popcorn_cart = spec("popcorn", POPCORN, 2, 12, 9, 2.2, "pour", "popcorn", 0.4, 20),
	vending_toys = spec("toys", TOYS, 4, 6, 8, 1.2, "drop", "vendDrop", 0.2, 20),
	claw_machine = spec("claw", PLUSH, 2, 8, 14, 1, "drop", "vendDrop", 0.4, 20),
	-- Entretenimento por ficha: peças que já existiam como decoração.
	arcade_cabinet = playSpec("arcade", 3, 25, 1.4, "blink", "scan", 0.4),
	foosball = playSpec("table", 2, 40, 1.2, "still", "vendDrop", 0, { seats = 2 }),
	ping_pong = playSpec("table", 2, 40, 1.4, "still", "vendDrop", 0, { seats = 2 }),
	basketball_hoop = playSpec("sport", 2, 15, 1.5, "hoops", "vendDrop", 0),
	strength_tester = playSpec("sport", 2, 10, 1.8, "blink", "bell", 0.1),
	coin_ride = playSpec("ride", 3, 20, 1.3, "rock", "vendDrop", 0.2),
	rocket_rider = playSpec("ride", 3, 20, 1.3, "rock", "vendDrop", 0),
	fire_truck_ride = playSpec("ride", 5, 25, 1.8, "rock", "vendDrop", 0.4),
	jukebox = playSpec("music", 2, 8, 2, "blink", "scan", 0.3),
	photo_booth = playSpec("photo", 6, 20, 1, "flash", "scan", 0.3),
	massage_chair = playSpec("relax", 8, 40, 1, "still", "scan", 0.4, { seat = { 0, 0.4 } }),
	coin_binoculars = playSpec("view", 2, 15, 1.3, "still", "vendDrop", 0, { back = true }),
	phone_charger = playSpec("charge", 1, 30, 1.6, "blink", "scan", 0.1, { seats = 3 }),
}) :: { [string]: Spec }

-- Níveis da diretriz: 30/45/60/90/120 unidades e 10/8/6/5/4 segundos viram
-- proporções do nível 1. cost = parte do preço da máquina.
Machines.LEVELS = table.freeze({
	{ units = 1, seconds = 1, pull = 1, cost = 0 },
	{ units = 1.5, seconds = 0.8, pull = 1.25, cost = 0.4 },
	{ units = 2, seconds = 0.6, pull = 1.5, cost = 0.6 },
	{ units = 3, seconds = 0.5, pull = 1.75, cost = 0.8 },
	{ units = 4, seconds = 0.4, pull = 2, cost = 1 },
}) :: { Level }

-- A 2ª máquina do mesmo tipo atrai 60% da primeira, a 3ª 36%... E o que
-- passar de FULL_PER_MIN clientes no terreno inteiro rende só OVER: uma empresa
-- só de máquinas funciona, mas encher o lote não multiplica a renda.
Machines.SAME_KIND = 0.6
Machines.FULL_PER_MIN = 12
Machines.OVER = 0.35
Machines.MAX_VISITORS = 8 -- clientes de máquina ao mesmo tempo (bonecos)
Machines.LINE = 2 -- esperando a vez em cada máquina
Machines.PATIENCE = 30 -- segundos na espera até desistir
Machines.LOOK_SECONDS = 2
Machines.PAY_SECONDS = 1.5
Machines.TAKE_SECONDS = 1
Machines.SECOND_UNIT = 0.3 -- chance de levar duas unidades
Machines.HISTORY_DAYS = 7

Machines.TAG = "EmpireVend" -- modelo de máquina em funcionamento no mundo

-- Grupos do painel "Máquinas" (tudo por categorias), por `kind`.
Machines.GROUPS = table.freeze({
	{ id = "drinks", kinds = set("soda water juice energy") },
	{ id = "snacks", kinds = set("snacks chocolate candy gum") },
	{ id = "hot", kinds = set("coffee popcorn") },
	{ id = "toys", kinds = set("toys claw") },
	{ id = "games", kinds = set("arcade table sport music") },
	{ id = "rides", kinds = set("ride") },
	{ id = "comfort", kinds = set("photo relax view charge") },
})

Machines.PLAY_BUSINESS = "fun" -- negócio das fichas no relatório
Machines.PLAY_FASTEST = 0.6 -- o uso pago encurta no máximo até aqui

-- Energia e manutenção ficam desligadas até o Breno aprovar a simulação
-- (docs/MACHINES.md). Não há cobrança escrita: ligar exige esse código.
Machines.COSTS = table.freeze({ energy = false, repair = false })

-- Produto que a máquina aceita. Embalagem grande (caixa com menos de 12) não
-- passa pela saída.
Machines.MIN_BOX = 12
function Machines.accepts(itemId: string, product: any): boolean
	local s = Machines.LIST[itemId]
	return s ~= nil
		and product ~= nil
		and product.unitsPerBox >= Machines.MIN_BOX
		and s.goods[product.family or product.id] == true
end

return table.freeze(Machines)
