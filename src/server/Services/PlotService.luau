--!strict
--[[
	PlotService: escrituras (terrenos do perfil) e slots (espaços do mapa neste
	servidor). Ver GDD, "Cidade e sistema de terrenos".

	- Ao carregar o perfil, cada escritura ocupa um slot livre, de preferência
	  no mesmo bairro, e o jogador é levado até lá.
	- ClaimPlot: o jogador pega um terreno livre (o primeiro é grátis). Tudo é
	  validado aqui: slot existe e está livre, limite de escrituras, saldo e
	  distância do jogador até o terreno.
	- Ao sair, os slots do jogador ficam livres para outros.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local City = require(ReplicatedStorage.Shared.Config.City)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local PlotLogic = require(script.Parent.Parent.Core.PlotLogic)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)
local TutorialService = require(script.Parent.TutorialService)
local WorldService = require(script.Parent.WorldService)

local PlotService = {}

local slots = City.slots()
local occupied: { [string]: number } = {} -- slotId -> UserId
local homes: { [Player]: { [string]: string } } = {} -- deedId -> slotId

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function materialize(player: Player, deedId: string, slotId: string)
	occupied[slotId] = player.UserId
	homes[player] = homes[player] or {}
	homes[player][deedId] = slotId
	local lot = WorldService.getLot(slotId)
	if lot then
		lot:SetAttribute("OwnerUserId", player.UserId)
		lot:SetAttribute("OwnerName", player.DisplayName)
		lot:SetAttribute("DeedId", deedId)
	end
end

local function release(player: Player)
	local mine = homes[player]
	homes[player] = nil
	if not mine then
		return
	end
	for _, slotId in mine do
		if occupied[slotId] == player.UserId then
			occupied[slotId] = nil
		end
		local lot = WorldService.getLot(slotId)
		if lot then
			lot:SetAttribute("OwnerUserId", 0)
			lot:SetAttribute("OwnerName", "")
			lot:SetAttribute("DeedId", nil)
		end
	end
end

-- Primeiro terreno do jogador neste servidor (para "Meu terreno").
function PlotService.homeSlot(player: Player): string?
	local mine = homes[player]
	if not mine then
		return nil
	end
	local best: string? = nil
	for _, slotId in mine do
		if best == nil or slotId < best then
			best = slotId
		end
	end
	return best
end

local function teleportHome(player: Player)
	local slotId = PlotService.homeSlot(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local target = slotId and WorldService.lotEntrance(slotId)
	if root and target then
		(root :: BasePart).CFrame = target
	end
end

local function onProfileLoaded(player: Player, profile: any)
	local deedIds = {}
	for deedId in profile.deeds do
		table.insert(deedIds, deedId)
	end
	table.sort(deedIds) -- ordem estável
	for _, deedId in deedIds do
		local deed = profile.deeds[deedId]
		local slotId = PlotLogic.assignSlot(slots, occupied, deed.size, deed.district)
		if slotId then
			materialize(player, deedId, slotId)
		else
			notify(player, "notify.noSlot")
		end
	end
	StateService.markDirty(player)
	if PlotService.homeSlot(player) then
		if player.Character then
			teleportHome(player)
		end
		player.CharacterAdded:Once(function()
			task.wait(0.2)
			teleportHome(player)
		end)
	end
end

local function claim(player: Player, slotId: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local slot = City.slotById(slotId)
	-- Distância: o jogador precisa estar perto do terreno.
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not slot or not root then
		return
	end
	local dx, dz = root.Position.X - slot.x, root.Position.Z - slot.z
	if math.sqrt(dx * dx + dz * dz) > Plots.CLAIM_DISTANCE then
		notify(player, "notify.tooFar")
		return
	end

	local ok, err, price = PlotLogic.validateClaim(profile, slot, occupied, Plots)
	if not ok then
		local key = ({
			slot_taken = "notify.plotTaken",
			max_deeds = "notify.maxDeeds",
			insufficient_funds = "notify.noFunds",
		})[err or ""] or "notify.plotTaken"
		notify(player, key)
		return
	end

	-- Reserva o slot antes de qualquer espera, para ninguém pegar junto.
	occupied[slot.id] = player.UserId
	local deedId = `deed_{HttpService:GenerateGUID(false)}`
	if price > 0 then
		local paid = EconomyService.transact(player, {
			id = `buy_{deedId}`,
			from = "personal",
			amount = price,
			reason = "plot.buy",
			category = "spend",
		})
		if not paid then
			occupied[slot.id] = nil
			notify(player, "notify.noFunds")
			return
		end
	end
	PlotLogic.createDeed(profile, deedId, slot, os.time())
	materialize(player, deedId, slot.id)
	StateService.markDirty(player)
	notify(player, "notify.plotClaimed", { id = slot.id })
	TutorialService.complete(player, "claimLot")
end

function PlotService.init()
	Players.PlayerRemoving:Connect(release)
	StateService.addProvider(function(player, state)
		state.homeSlotId = PlotService.homeSlot(player)
	end)
end

function PlotService.start()
	DataService.onProfileLoaded(onProfileLoaded)

	SecurityService.listen("ClaimPlot", {
		capacity = 3,
		perSecond = 1,
		validate = function(slotId: any, ...)
			return select("#", ...) == 0 and Validate.identifier(slotId, 8)
		end,
	}, claim)

	SecurityService.listen("GoHome", {
		capacity = 2,
		perSecond = 0.5,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, teleportHome)
end

return PlotService
