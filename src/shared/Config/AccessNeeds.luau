--!strict
--[[
	AccessNeeds: de que lado cada objeto funcional é usado, e por quem.
	Objeto funcional novo entra aqui (o teste de acesso confere os da loja).

	side: "front" (lado +Z do modelo), "back", "any" (qualquer lado serve) ou
	      "inside" (a própria faixa da porta de doca).
	who:  "customer" passa por portas; "staff" passa também pela porta de doca.
	stop: true = sem isso o objeto para de funcionar; false = só avisa.
]]

local AccessNeeds = {}

export type Need = { side: string, who: string, role: string, stop: boolean }

local customer: Need = { side = "front", who = "customer", role = "customer", stop = true }
local around: Need = { side = "any", who = "customer", role = "customer", stop = true }
local queue: Need = { side = "front", who = "customer", role = "queue", stop = true }
-- Só aviso: lojas de antes desta regra têm balcão encostado na parede e não
-- podem parar de vender por causa da atualização.
local operator: Need = { side = "back", who = "staff", role = "operator", stop = false }
local storage: Need = { side = "front", who = "staff", role = "staff", stop = true }
local dock: Need = { side = "inside", who = "staff", role = "dock", stop = false }
local landing: Need = { side = "front", who = "customer", role = "landing", stop = false }

local needs: { [string]: { Need } } = {
	checkout = { queue, operator },
	coin_binoculars = { { side = "back", who = "customer", role = "customer", stop = true } },
	self_checkout = { queue },
	self_kiosk = { queue },
	counter = { queue, operator },
	bank_teller = { queue, operator },
	counter_wood = { queue, operator },
	counter_marble = { queue, operator },
	counter_glass = { queue, operator },
	bank_teller_marble = { queue, operator },
	bank_teller_modern = { queue, operator },
	pallet_rack = { storage },
	pizza_oven = { { side = "front", who = "staff", role = "staff", stop = false } },
	pallet = { { side = "any", who = "staff", role = "staff", stop = true } },
	dock_door = { dock },
	elevator = { landing },
}
for _, id in
	{
		"shelf",
		"shelf_wide",
		"shelf_store",
		"shelf_grocery",
		"fridge",
		"fridge_drinks",
		"fridge_dairy",
		"coffee_machine",
		"pastry_case",
		"stove",
		"clothes_rack",
		"shoe_shelf",
		"jewel_case",
		"acai_station",
		"icecream_freezer",
		"griddle",
		"kitchen_line",
		"fitting_room",
		"atm",
		"restroom",
		"cinema_seats",
		"hotel_room_single",
		"hotel_room_double",
		"hotel_suite",
		"hotel_room_single_wood",
		"hotel_room_double_modern",
		"hotel_suite_royal",
		"parts_shelf",
		"office_room",
		"office_booth",
		"coffee_bar_classic",
		"coffee_bar_modern",
		"acai_station_wood",
		"bigacai_station",
		"bigacai_kiosk",
		"bigacai_freezer",
		"icecream_display",
		"clothes_wall",
		"clothes_table",
		"shoe_wall",
		"fitting_room_modern",
		"jewel_case_marble",
		"jewel_case_modern",
		"jewel_tower",
		"accessory_shelf",
		"gondola_end",
		"produce_stand",
		"produce_stand_metal",
		"freezer_upright",
		"butcher_counter",
		"deli_counter",
		"bread_rack",
		"oven_industrial",
		"fryer",
		"buffet_counter",
		"parking_meter",
		"parking_kiosk",
		"vending_machine",
		"vending_water",
		"vending_juice",
		"vending_energy",
		"vending_snacks",
		"vending_chocolate",
		"vending_candy",
		"vending_coffee",
		"vending_toys",
		"gumball_machine",
		"popcorn_cart",
		"claw_machine",
		"arcade_cabinet",
		"foosball",
		"ping_pong",
		"basketball_hoop",
		"strength_tester",
		"coin_ride",
		"rocket_rider",
		"fire_truck_ride",
		"jukebox",
		"photo_booth",
		"massage_chair",
		"phone_charger",
	}
do
	needs[id] = { customer }
end
for _, id in
	{
		"display_table",
		"freezer_island",
		"demo_table",
		"demo_table_wood",
		"demo_table_computers",
		"treadmill",
		"exercise_bike",
		"weight_bench",
		"service_bay",
		"service_bay_scissor",
		"service_bay_wash",
		"car_showcase",
		"car_showcase_premium",
		"car_showcase_lot",
		"mall_store",
		"mall_kiosk",
	}
do
	needs[id] = { around }
end
AccessNeeds.ITEMS = needs

-- Peças de borda que não são porta de loja e mesmo assim deixam passar a pé.
AccessNeeds.OPEN_EDGES = { parking_gate = true } :: { [string]: boolean }

-- Objetos por onde se passa por baixo ou por cima (além dos baixinhos).
AccessNeeds.STEP_HEIGHT = 1.2
AccessNeeds.WALK_UNDER = {
	string_lights = true,
	brand_fascia = true,
	pergola = true,
	gazebo = true,
	shade_sail = true,
	food_tent = true,
	garden_arch = true,
	entrance_arch = true,
	garden_bridge = true,
	parasol_table = false,
} :: { [string]: boolean }

return AccessNeeds
