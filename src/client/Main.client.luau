--!strict
--[[
	Empire Tycoon Inc. - ponto de entrada do cliente.
	Mesma ideia do servidor: ordem fixa, init() de todos e depois start().
	O cliente só desenha e envia intenções; nunca decide valores.
]]

local Controllers = script.Parent:WaitForChild("Controllers")

local ORDER = {
	"BrandController",
	"SoundController",
	"PromptController",
	"HudController",
	"SettingsController",
	"SignController",
	"BuildController",
	"ExpandController",
	"AccessController",
	"MapController",
	"OrderGuideController",
	"DeliveryController",
	"SupplyController",
	"HelpController",
	"StoreController",
	"MachineController",
	"RecipeMenuController",
	"OvenController",
	"VehicleController",
	"RewardsController",
	"PremiumController",
	"AdminController",
	"CharacterController",
	"ElevatorController",
	"ParkingController",
	"FuelController",
	"DriveThruController",
	"TutorialController",
	"DoorController",
	"DecorAnimController",
	"GoodsController",
	"BasketController",
	"CupController",
	"CheckoutController",
	"CrowdController",
	"PerfController",
	"TrafficController",
}

local loaded: { any } = {}
for _, name in ORDER do
	local moduleScript = Controllers:WaitForChild(name)
	table.insert(loaded, (require :: any)(moduleScript))
end

for _, controller in loaded do
	if type(controller.init) == "function" then
		controller.init()
	end
end

for _, controller in loaded do
	if type(controller.start) == "function" then
		task.spawn(controller.start)
	end
end
