--!strict
--[[
	PaidParkingService: estacionamento pago (Config/PaidParking).

	O ShopService avisa quando um cliente chega de carro e quando ele compra; a
	cada passo, quem já foi embora tem a permanência cobrada. As cobranças são
	somadas e entram no livro-caixa a cada FLUSH_SECONDS, no negócio "parking".
	A escolha de quem paga fica em shop.parking (chave opcional do perfil).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local PaidParking = require(ReplicatedStorage.Shared.Config.PaidParking)
local ParkingFee = require(ReplicatedStorage.Shared.Logic.ParkingFee)
local SpotLogic = require(ReplicatedStorage.Shared.Logic.SpotLogic)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)
local AccessService = require(script.Parent.AccessService)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local PaidParkingService = {}

type Lot = {
	stays: { [number]: ParkingFee.Stay },
	due: number, -- já cobrado, ainda fora do livro-caixa
	dueStays: number,
	acc: number,
	paid: number, -- carros que pagaram desde que a empresa carregou
	earned: number,
}
local lots: { [any]: Lot } = setmetatable({}, { __mode = "k" }) :: any

local function lotOf(profile: any): Lot
	local lot = lots[profile]
	if not lot then
		lot = { stays = {}, due = 0, dueStays = 0, acc = 0, paid = 0, earned = 0 }
		lots[profile] = lot
	end
	return lot
end

local function survey(profile: any): ParkingFee.Survey
	return ParkingFee.survey(
		profile.estate.layout,
		SpotLogic.isSpot,
		AccessService.inoperative(profile)
	)
end

function PaidParkingService.demand(profile: any): number
	local mode = ParkingFee.mode(profile.shop.parking)
	if mode == "free" then
		return 1
	end
	return ParkingFee.demand(mode, survey(profile))
end

-- Cliente chegou de carro. Sem cobrança ligada ou sem equipamento livre, o
-- carro para de graça e não é anotado.
function PaidParkingService.arrived(profile: any, id: number)
	if ParkingFee.mode(profile.shop.parking) == "free" then
		return
	end
	local s = survey(profile)
	if s.missing then
		return
	end
	local lot = lotOf(profile)
	local inside = 0
	for _ in lot.stays do
		inside += 1
	end
	if inside < s.covered then
		lot.stays[id] = { t = 0, bought = false }
	end
end

function PaidParkingService.sold(profile: any, id: number)
	local lot = lots[profile]
	local stay = lot and lot.stays[id]
	if stay then
		stay.bought = true
	end
end

-- Onde o cliente para a pé para pagar antes de voltar ao carro (nil = não paga).
function PaidParkingService.payPoint(player: Player, id: number, from: Vector3): Vector3?
	local profile = DataService.getProfile(player)
	local territory = EstateService.territoryOf(player)
	local lot = profile and lots[profile]
	local stay = lot and lot.stays[id]
	if
		not profile
		or not territory
		or not stay
		or ParkingFee.charge(ParkingFee.mode(profile.shop.parking), stay) == 0
	then
		return nil
	end
	local best, bestGap = nil, math.huge
	for _, pid in survey(profile).meters do
		local cf = BuildService.itemCFrame(territory, profile.estate.layout[pid])
		if cf then
			local at = cf:PointToWorldSpace(Vector3.new(0, 0, Estate.CELL))
			local gap = (at - from).Magnitude
			if gap < bestGap then
				best, bestGap = at, gap
			end
		end
	end
	return best
end

local function flush(player: Player, profile: any, lot: Lot)
	lot.acc = 0
	local amount, cars = lot.due, lot.dueStays
	if amount <= 0 then
		return
	end
	lot.due, lot.dueStays = 0, 0
	if not profile.businesses[PaidParking.BUSINESS] then
		profile.businesses[PaidParking.BUSINESS] = ProfileSchema.defaultBusiness()
	end
	local ok = EconomyService.transact(player, {
		to = "personal",
		business = PaidParking.BUSINESS,
		amount = amount,
		reason = "parking.stay",
		category = "revenue",
	})
	if ok then
		lot.paid += cars
		lot.earned += amount
		StateService.markDirty(player)
	end
end

-- customers: quem ainda está na empresa (sim.customers).
function PaidParkingService.step(
	player: Player,
	profile: any,
	customers: { { id: number } },
	dt: number
)
	local lot = lots[profile]
	if not lot then
		return
	end
	local here: { [number]: boolean } = {}
	for _, c in customers do
		here[c.id] = true
	end
	local mode = ParkingFee.mode(profile.shop.parking)
	for id, stay in lot.stays do
		stay.t += dt
		if not here[id] then
			lot.stays[id] = nil
			local fee = ParkingFee.charge(mode, stay)
			if fee > 0 then
				lot.due += fee
				lot.dueStays += 1
			end
		end
	end
	lot.acc += dt
	-- Loja vazia: lança já, porque fechada o passo para de rodar.
	if lot.acc >= PaidParking.FLUSH_SECONDS or #customers == 0 then
		flush(player, profile, lot)
	end
end

function PaidParkingService.setMode(player: Player, mode: string)
	local profile = DataService.getProfile(player)
	if not profile or not ParkingFee.isMode(mode) then
		return
	end
	if mode ~= "free" then
		local missing = survey(profile).missing
		if missing then
			NetService.get("Notify"):FireClient(player, `notify.parking.{missing}`)
			return
		end
	end
	profile.shop.parking = { mode = mode }
	NetService.get("Notify"):FireClient(player, `notify.parking.mode.{mode}`)
	StateService.markDirty(player)
end

function PaidParkingService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local s = survey(profile)
		local lot = lots[profile]
		local inside = 0
		if lot then
			for _ in lot.stays do
				inside += 1
			end
		end
		state.parking = {
			mode = ParkingFee.mode(profile.shop.parking),
			spots = s.spots,
			covered = s.covered,
			missing = s.missing,
			inside = inside,
			paid = if lot then lot.paid else 0,
			earned = if lot then lot.earned else 0,
		}
	end)
end

function PaidParkingService.start()
	SecurityService.listen("SetParkingMode", {
		capacity = 4,
		perSecond = 1,
		validate = function(mode: any, ...)
			return select("#", ...) == 0 and ParkingFee.isMode(mode)
		end,
	}, PaidParkingService.setMode)
end

return PaidParkingService
