--!strict
-- Roda todos os testes automáticos com o Lune:  lune run tests/run
-- Sai com código 1 se algum teste falhar (o CI usa isso).

local process = require("@lune/process")
local TestKit = require("./TestKit")

local SPECS = {
	"./specs/ProfileSchemaSpec",
	"./specs/ProfileSessionSpec",
	"./specs/LedgerSpec",
	"./specs/FuelSpec",
	"./specs/PiecePromptSpec",
	"./specs/DriveThruSpec",
	"./specs/ParkingFeeSpec",
	"./specs/ReceiptProcessorSpec",
	"./specs/SharedSpec",
	"./specs/GoodsLayoutSpec",
	"./specs/DevFillSpec",
	"./specs/CitySpec",
	"./specs/EstateLogicSpec",
	"./specs/BuildLogicSpec",
	"./specs/ElevatorLogicSpec",
	"./specs/BankLogicSpec",
	"./specs/MallLogicSpec",
	"./specs/UniformLogicSpec",
	"./specs/CatalogSearchSpec",
	"./specs/FleetLogicSpec",
	"./specs/BrandLogicSpec",
	"./specs/CampaignLogicSpec",
	"./specs/FinanceLogicSpec",
	"./specs/LoanLogicSpec",
	"./specs/TrafficLogicSpec",
	"./specs/NpcStyleSpec",
	"./specs/CrowdPathSpec",
	"./specs/NavLogicSpec",
	"./specs/ProgressionSimSpec",
	"./specs/DemoMallSpec",
	"./specs/SecuritySpec",
	"./specs/EconomySimSpec",
	"./specs/LeakSpec",
	"./specs/IconSpec",
	"./specs/SoundsSpec",
	"./specs/ModalSpec",
	"./specs/ClickReachSpec",
	"./specs/HelpSpec",
	"./specs/OrbitCameraSpec",
	"./specs/PromptTextSpec",
	"./specs/ManagerLogicSpec",
	"./specs/TutorialLogicSpec",
	"./specs/StaffLogicSpec",
	"./specs/DriverLogicSpec",
	"./specs/DealerLogicSpec",
	"./specs/WorkshopLogicSpec",
	"./specs/CinemaLogicSpec",
	"./specs/HotelLogicSpec",
	"./specs/GymLogicSpec",
	"./specs/MachineLogicSpec",
	"./specs/ContractLogicSpec",
	"./specs/RecipeLogicSpec",
	"./specs/BakeryLogicSpec",
	"./specs/CatalogSpec",
	"./specs/CatalogIndexSpec",
	"./specs/CatalogFindSpec",
	"./specs/FolderSpec",
	"./specs/SegmentKitsSpec",
	"./specs/BrandsSpec",
	"./specs/PacksSpec",
	"./specs/DemoBrandsSpec",
	"./specs/LostKeysSpec",
	"./specs/ParkingSpec",
	"./specs/SpotLogicSpec",
	"./specs/AccessSpec",
	"./specs/AccessRouteSpec",
	"./specs/RampSpec",
	"./specs/SegmentAccessSpec",
	"./specs/DemoStoreSpec",
	"./specs/CornerShopSpec",
	"./specs/StockLogicSpec",
	"./specs/ShopLogicSpec",
	"./specs/MissionSpec",
	"./specs/AssetsSpec",
	"./specs/PerformanceSpec",
	"./specs/DeploySpec",
	"./specs/RewardLogicSpec",
	"./specs/GraphicsSpec",
	"./specs/PremiumSpec",
	"./specs/EventSpec",
	"./specs/AdminSpec",
	"./specs/OrderLogicSpec",
	"./specs/SupplyIndexSpec",
	"./specs/PickupGuideSpec",
}

local kit, results = TestKit.new()
for _, path in SPECS do
	print(path)
	local spec = (require :: any)(path)
	spec(kit)
end

local passed, failed, failures = results()
print("")
print(`Resultado: {passed} passaram, {failed} falharam`)
if failed > 0 then
	for _, failure in failures do
		print(" - " .. failure)
	end
	process.exit(1)
end
