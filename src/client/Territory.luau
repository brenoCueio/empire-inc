--!strict
--[[
	Territory: ajuda o cliente a achar o próprio território, o layout já
	construído (lido dos atributos dos itens) e a montar o contexto do
	BuildLogic para a pré-visualização. O servidor sempre revalida.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Build = require(ReplicatedStorage.Shared.Config.Build)
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local PartCount = require(ReplicatedStorage.Shared.Build.PartCount)
local EstateLogic = require(ReplicatedStorage.Shared.Logic.EstateLogic)
local Parking = require(ReplicatedStorage.Shared.Logic.Parking)
local SpotLogic = require(ReplicatedStorage.Shared.Logic.SpotLogic)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local ClientState = require(script.Parent.ClientState)

local Territory = {}

Territory.SURFACE_Y = City.GROUND_Y + 1

function Territory.spec(): any?
	local state = ClientState.get()
	local id = state and state.estate and state.estate.territoryId
	return id and City.territoryById(id)
end

-- Modelo do território no Workspace (pode ainda não ter chegado pelo streaming).
function Territory.model(): Model?
	local spec = Territory.spec()
	local city = Workspace:FindFirstChild("City")
	local folder = city and city:FindFirstChild("Territories")
	return spec and folder and folder:FindFirstChild(spec.id) :: Model?
end

function Territory.items(): Instance?
	local model = Territory.model()
	return model and model:FindFirstChild("Items")
end

-- Território no formato do EstateLogic, a partir do estado do servidor.
function Territory.estateLike(): any?
	local state = ClientState.get()
	local e = state and state.estate
	if not e then
		return nil
	end
	local parcels = {}
	for _, key in e.parcels do
		parcels[key] = true
	end
	return {
		parcels = parcels,
		floors = e.floors,
		premiumFloors = e.premiumFloors,
		cashBought = 0,
		spots = e.spots,
	}
end

-- Layout já lido, mantido em dia pela chegada e saída de peças. Ler os
-- atributos de milhares de peças a cada movimento do mouse travava o aparelho.
-- O servidor refaz o modelo a cada mudança (cor, lugar), então entrar e sair
-- da pasta cobre tudo.
local byPid: { [string]: any } = {}
local watched: Instance? = nil
local links: { RBXScriptConnection } = {}
local changes = 0

local read: (Instance) -> ()
function read(model: Instance)
	local pid = model:GetAttribute("Pid")
	if pid then
		changes += 1
		byPid[pid] = {
			i = model:GetAttribute("ItemId"),
			x = model:GetAttribute("X"),
			z = model:GetAttribute("Z"),
			f = model:GetAttribute("F"),
			r = model:GetAttribute("R"),
			c = model:GetAttribute("C"),
			m = model:GetAttribute("M"),
			a = model:GetAttribute("A"),
			o = model:GetAttribute("O"),
			t = if model:GetAttribute("Free") then 0 else 1,
			model = model,
		}
	else
		-- Chegou antes dos dados: lê quando eles chegarem.
		model:GetAttributeChangedSignal("Pid"):Once(function()
			if model.Parent == watched then
				read(model)
			end
		end)
	end
end

local function sync()
	local items = Territory.items()
	if items == watched then
		return
	end
	for _, link in links do
		link:Disconnect()
	end
	table.clear(links)
	byPid = {}
	watched = items
	changes += 1
	if not items then
		return
	end
	for _, model in items:GetChildren() do
		read(model)
	end
	table.insert(links, items.ChildAdded:Connect(read))
	table.insert(
		links,
		items.ChildRemoved:Connect(function(model)
			local pid = model:GetAttribute("Pid")
			-- A peça refeita pode entrar antes de a antiga sair.
			if type(pid) == "string" and byPid[pid] and byPid[pid].model == model then
				byPid[pid] = nil
				changes += 1
			end
		end)
	)
end

-- Cópia da lista: quem chama pode pôr e tirar peças dela (pré-visualização),
-- mas não deve mudar as fichas.
function Territory.layout(): { [string]: any }
	sync()
	return table.clone(byPid)
end

-- Muda quando uma peça entra, sai ou é refeita.
function Territory.revision(): number
	sync()
	return changes
end

function Territory.modelOf(pid: string): Model?
	sync()
	local e = byPid[pid]
	return e and e.model
end

function Territory.ctx(): any?
	local estate = Territory.estateLike()
	if not estate then
		return nil
	end
	return {
		getItem = Catalog.get,
		gridN = Estate.gridCells(),
		maxFloors = Estate.MAX_FLOORS,
		basements = Estate.BASEMENT_FLOORS,
		maxItems = Estate.MAX_ITEMS,
		maxParts = Estate.MAX_PARTS,
		partsOf = PartCount.ofId,
		ownsCell = function(x, z)
			return EstateLogic.ownsCell(estate, x, z, Estate)
		end,
		floorAllowed = function(f)
			return EstateLogic.floorAllowed(estate, f, Estate)
		end,
		sellRefund = Build.SELL_REFUND,
		undoWindow = Build.UNDO_WINDOW,
		paletteSize = #Build.PALETTE,
		materialCount = #Build.MATERIALS,
		placeRule = function(layout, itemId, x, z, f, r)
			local why =
				Parking.check(layout, Catalog, BuildLogic, Estate.gridCells(), itemId, x, z, f, r)
			return why and `parking_{why}` :: any
		end,
		priceOf = function(layout, itemId)
			return SpotLogic.priceOf(layout, estate.spots or 0, itemId)
		end,
	}
end

-- Mesmo cálculo do servidor (BuildService.itemCFrame).
function Territory.itemCFrame(item: any, x: number, z: number, f: number, r: number): CFrame?
	local spec = Territory.spec()
	if not spec then
		return nil
	end
	local lx, lz = BuildLogic.localCenter(item, x, z, r, Estate.CELL)
	local wx, wz = City.localToWorld(spec, lx, lz)
	local y = Territory.SURFACE_Y + f * Estate.FLOOR_HEIGHT
	return CFrame.new(wx, y, wz) * CFrame.Angles(0, City.yaw(spec) - r * math.pi / 2, 0)
end

-- Ponto do mundo -> coordenadas locais do território (canto frente-esquerda).
-- CFrame de um ponto local (lx, lz) do território, girado como o território.
function Territory.frameAt(lx: number, lz: number, y: number): CFrame?
	local spec = Territory.spec()
	if not spec then
		return nil
	end
	local wx, wz = City.localToWorld(spec, lx, lz)
	return CFrame.new(wx, y, wz) * CFrame.Angles(0, City.yaw(spec), 0)
end

function Territory.toLocal(position: Vector3): (number, number)
	local spec = Territory.spec()
	if not spec then
		return 0, 0
	end
	return City.worldToLocal(spec, position.X, position.Z)
end

return Territory
