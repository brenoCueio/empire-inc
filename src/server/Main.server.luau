--!strict
--[[
	Empire Tycoon Inc. - ponto de entrada do servidor.

	Inicialização em duas fases, numa ORDEM FIXA (sem depender da ordem das
	pastas): primeiro init() de todos, depois start() de todos.
	Para adicionar um serviço: crie o módulo em Services/ e coloque o nome aqui.
]]

local Services = script.Parent.Services

local ORDER = {
	"NetService",
	"WorldService",
	"DataService",
	"SecurityService",
	"StateService",
	"EconomyService",
	"MonetizationService",
	"TutorialService",
	"EstateService",
	"BuildService",
	"AccessService",
	"PaidParkingService",
	"FuelService",
	"DriveThruService",
	"MachineService",
	"BakeryService",
	"ShopService",
	"VehicleService",
	"SupplyService",
	"BrandService",
	"FolderService",
	"LoanService",
	"MissionService",
	"LiveOpsService",
	"StatsService",
	"RewardService",
	"EventService",
	"PromoService",
	"MailService",
	"AdminService",
	"PremiumService",
	"DevToolsService",
}

local loaded: { { name: string, module: any } } = {}
for _, name in ORDER do
	local moduleScript = Services:FindFirstChild(name)
	assert(moduleScript and moduleScript:IsA("ModuleScript"), `Serviço não encontrado: {name}`)
	table.insert(loaded, { name = name, module = (require :: any)(moduleScript) })
end

for _, entry in loaded do
	if type(entry.module.init) == "function" then
		entry.module.init()
	end
end

for _, entry in loaded do
	if type(entry.module.start) == "function" then
		task.spawn(entry.module.start)
	end
end

print("[Empire Tycoon Inc.] servidor iniciado")
