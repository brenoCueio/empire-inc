--!strict
--[[
	PlotController: placas dos terrenos e botão de compra.

	- Escreve o texto das placas no idioma do jogador (o servidor só guarda
	  atributos: OwnerUserId, OwnerName, District).
	- Cria, só neste cliente, um ProximityPrompt "Pegar este terreno" nos
	  terrenos livres enquanto o jogador ainda pode ter mais um. Funciona com
	  tecla (PC) e toque (celular).
	- O pedido vai ao servidor, que valida tudo de novo.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Plots = require(ReplicatedStorage.Shared.Config.Plots)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientState = require(script.Parent.Parent.ClientState)

local PlotController = {}

local player = Players.LocalPlayer
local remotes: Folder
local lotsFolder: Folder
local prompts: { [Model]: ProximityPrompt } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function canClaimMore(state: Types.ClientState?): boolean
	return state ~= nil and state.deedCount < state.maxDeeds
end

local function priceText(state: Types.ClientState?, size: string): string
	if state and state.deedCount == 0 and Plots.FIRST_LOT_FREE then
		return t("plot.free")
	end
	local price = Plots.PRICE[size] or 0
	return t("plot.price", { price = Format.integer(price, ClientState.locale()) })
end

local function refreshLot(lot: Model)
	local state = ClientState.get()
	local ownerId = lot:GetAttribute("OwnerUserId") or 0
	local board = lot:FindFirstChild("SignBoard")
	local gui = board and board:FindFirstChild("Gui")
	if gui then
		local title = gui:FindFirstChild("Title") :: TextLabel?
		local subtitle = gui:FindFirstChild("Subtitle") :: TextLabel?
		local district = t(`district.{lot:GetAttribute("District")}`)
		if title and subtitle then
			if ownerId == 0 then
				title.Text = t("plot.forSale")
				subtitle.Text = priceText(state, lot:GetAttribute("Size") or "P")
			elseif ownerId == player.UserId then
				title.Text = t("plot.yours")
				subtitle.Text = t("plot.district", { district = district })
			else
				title.Text = t("plot.ownedBy", { name = lot:GetAttribute("OwnerName") or "?" })
				subtitle.Text = t("plot.district", { district = district })
			end
		end
	end

	local wantPrompt = ownerId == 0 and canClaimMore(state)
	local prompt = prompts[lot]
	if wantPrompt and not prompt and board then
		local newPrompt = Instance.new("ProximityPrompt")
		newPrompt.Name = "ClaimPrompt"
		newPrompt.KeyboardKeyCode = Enum.KeyCode.E
		newPrompt.HoldDuration = 0.4
		newPrompt.MaxActivationDistance = 14
		newPrompt.RequiresLineOfSight = false
		newPrompt.Triggered:Connect(function()
			(remotes:WaitForChild("ClaimPlot") :: RemoteEvent):FireServer(lot.Name)
		end)
		newPrompt.Parent = board
		prompts[lot] = newPrompt
		prompt = newPrompt
	elseif not wantPrompt and prompt then
		prompt:Destroy()
		prompts[lot] = nil
		prompt = nil
	end
	if prompt then
		prompt.ActionText = t("plot.claimAction")
		prompt.ObjectText = t("plot.claimObject", { id = lot.Name })
	end
end

local function refreshAll()
	for _, lot in lotsFolder:GetChildren() do
		if lot:IsA("Model") then
			refreshLot(lot)
		end
	end
end

-- Terreno livre mais próximo de uma posição (usado pelo tutorial).
function PlotController.nearestFreeLot(position: Vector3): Model?
	local best: Model? = nil
	local bestDistance = math.huge
	if not lotsFolder then
		return nil
	end
	for _, lot in lotsFolder:GetChildren() do
		if lot:IsA("Model") and (lot:GetAttribute("OwnerUserId") or 0) == 0 then
			local board = lot:FindFirstChild("SignBoard") :: BasePart?
			if board then
				local distance = (board.Position - position).Magnitude
				if distance < bestDistance then
					best, bestDistance = lot, distance
				end
			end
		end
	end
	return best
end

function PlotController.init()
	remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
end

function PlotController.start()
	local city = Workspace:WaitForChild("City")
	lotsFolder = city:WaitForChild("Lots") :: Folder
	for _, lot in lotsFolder:GetChildren() do
		if lot:IsA("Model") then
			lot:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
				refreshLot(lot)
			end)
		end
	end
	ClientState.subscribe(function()
		refreshAll()
	end)
	refreshAll()
end

return PlotController
