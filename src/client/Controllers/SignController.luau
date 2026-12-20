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

local function writeKeySign(board: Instance)
	local key = board:GetAttribute("TextKey")
	if type(key) ~= "string" then
		return
	end
	local gui = board:FindFirstChild("Gui")
	local label = gui and gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		local arg = board:GetAttribute("TextArg")
		label.Text = t(key, if arg ~= nil then { arg = arg } else nil)
	end
end

local function writeTerritorySign(model: Instance)
	local board = model:FindFirstChild("SignBoard")
	local gui = board and board:FindFirstChild("Gui")
	if not gui then
		return
	end
	local title = gui:FindFirstChild("Title") :: TextLabel?
	local subtitle = gui:FindFirstChild("Subtitle") :: TextLabel?
	local footer = gui:FindFirstChild("Footer") :: TextLabel?
	local ownerId = model:GetAttribute("OwnerUserId")
	local ownerName = model:GetAttribute("OwnerName")
	if title then
		title.Text = t("territory.title", { number = model:GetAttribute("Number") })
	end
	if subtitle then
		if ownerId == player.UserId then
			subtitle.Text = t("territory.yours")
		elseif type(ownerId) == "number" and ownerId ~= 0 then
			subtitle.Text = t("territory.ownedBy", { name = ownerName })
		else
			subtitle.Text = t("territory.free")
		end
	end
	if footer then
		local district = t("district." .. tostring(model:GetAttribute("District")))
		local address = model:GetAttribute("Address") or ""
		footer.Text = `{address} • {district}`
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
