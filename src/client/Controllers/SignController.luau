--!strict
--[[
	SignController: escreve as placas da cidade no idioma do jogador.

	- Placas com atributo TextKey (prefeitura, banco, praça...) recebem
	  Strings.get(TextKey, idioma, { arg = TextArg }).
	- Placas dos territórios mostram número, dono e endereço, e mudam
	  quando o dono muda (atributos OwnerUserId/OwnerName).
	Com StreamingEnabled as placas chegam aos poucos, então tudo é feito
	também quando uma peça nova aparece no Workspace.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)

local SignController = {}

local player = Players.LocalPlayer
local locale = ""
local watchedTerritories: { [Instance]: boolean } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

-- Uma placa tem uma SurfaceGui por face (frente e verso).
local function surfaces(board: Instance): { Instance }
	local list = {}
	for _, child in board:GetChildren() do
		if child:IsA("SurfaceGui") then
			table.insert(list, child)
		end
	end
	return list
end

local function setText(gui: Instance, name: string, text: string)
	local label = gui:FindFirstChild(name)
	if label and label:IsA("TextLabel") then
		label.Text = text
	end
end

local function writeKeySign(board: Instance)
	local key = board:GetAttribute("TextKey")
	if type(key) ~= "string" then
		return
	end
	local arg = board:GetAttribute("TextArg")
	local text = t(key, if arg ~= nil then { arg = arg } else nil)
	for _, gui in surfaces(board) do
		setText(gui, "Text", text)
	end
end

local function writeTerritorySign(model: Instance)
	local board = model:FindFirstChild("SignBoard")
	if not board then
		return
	end
	local ownerId = model:GetAttribute("OwnerUserId")
	local ownerName = model:GetAttribute("OwnerName")
	local title = t("territory.title", { number = model:GetAttribute("Number") })
	local subtitle
	local brand = model:GetAttribute("Brand")
	if type(brand) == "string" and brand ~= "" and type(ownerId) == "number" and ownerId ~= 0 then
		subtitle = if ownerId == player.UserId then `{brand} • {t("territory.yours")}` else brand
	elseif ownerId == player.UserId then
		subtitle = t("territory.yours")
	elseif type(ownerId) == "number" and ownerId ~= 0 then
		subtitle = t("territory.ownedBy", { name = ownerName })
	else
		subtitle = t("territory.free")
	end
	local district = t("district." .. tostring(model:GetAttribute("District")))
	local address = model:GetAttribute("Address") or ""
	-- Bairro com nome (fila 24) + zona (Centro, Comercial...).
	local hood = model:GetAttribute("Neighborhood")
	local footer = if type(hood) == "string" and hood ~= district
		then `{address} • {hood} ({district})`
		else `{address} • {district}`
	for _, gui in surfaces(board) do
		setText(gui, "Title", title)
		setText(gui, "Subtitle", subtitle)
		setText(gui, "Footer", footer)
	end
end

local function watchTerritory(model: Instance)
	if watchedTerritories[model] then
		writeTerritorySign(model)
		return
	end
	watchedTerritories[model] = true
	writeTerritorySign(model)
	model:GetAttributeChangedSignal("OwnerName"):Connect(function()
		writeTerritorySign(model)
	end)
	model:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		writeTerritorySign(model)
	end)
	model:GetAttributeChangedSignal("Brand"):Connect(function()
		writeTerritorySign(model)
	end)
	model.Destroying:Connect(function()
		watchedTerritories[model] = nil
	end)
end

local function consider(instance: Instance)
	if instance:GetAttribute("TextKey") ~= nil then
		-- A Gui pode chegar um instante depois da peça.
		task.defer(writeKeySign, instance)
	elseif instance:GetAttribute("TerritoryId") ~= nil then
		task.defer(watchTerritory, instance)
	elseif
		instance.Name == "SignBoard"
		and instance.Parent
		and instance.Parent:GetAttribute("TerritoryId")
	then
		task.defer(writeTerritorySign, instance.Parent)
	elseif instance:IsA("TextLabel") or instance:IsA("SurfaceGui") then
		-- Com streaming, a Gui/texto pode chegar depois da placa: reescreve.
		local board = instance:FindFirstAncestorWhichIsA("BasePart")
		if board then
			if board:GetAttribute("TextKey") ~= nil then
				task.defer(writeKeySign, board)
			elseif board.Name == "SignBoard" and board.Parent then
				task.defer(writeTerritorySign, board.Parent)
			end
		end
	end
end

local function rewriteAll()
	local city = Workspace:FindFirstChild("City")
	if not city then
		return
	end
	for _, d in city:GetDescendants() do
		if d:GetAttribute("TextKey") ~= nil then
			writeKeySign(d)
		elseif d:GetAttribute("TerritoryId") ~= nil then
			watchTerritory(d)
		end
	end
end

function SignController.start()
	Workspace.DescendantAdded:Connect(consider)
	rewriteAll()
	ClientState.subscribe(function(state)
		if state.locale ~= locale then
			locale = state.locale
			rewriteAll()
		end
	end)
end

return SignController
