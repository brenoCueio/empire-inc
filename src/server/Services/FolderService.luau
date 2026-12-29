--!strict
--[[
	FolderService: pastas de favoritos do Construir (regras em FolderLogic).

	Só o dono vê as próprias pastas, mas o nome é texto digitado e por isso
	passa pelo filtro do Roblox antes de ser salvo. Se o filtro censurar ou
	não responder, nada muda.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local FolderLogic = require(ReplicatedStorage.Shared.Logic.FolderLogic)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local BrandService = require(script.Parent.BrandService)
local DataService = require(script.Parent.DataService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local FolderService = {}

local busy: { [Player]: boolean } = {}

local function finish(player: Player, profile: any, folders: any, err: string?)
	if err then
		NetService.get("Notify"):FireClient(player, `notify.folder.{err}`, {
			max = if err == "itemsFull" then FolderLogic.ITEMS_MAX else FolderLogic.MAX,
		})
		return
	end
	-- Sem pastas, a chave sai do perfil.
	profile.settings.folders = if #folders > 0 then folders else nil
	StateService.markDirty(player)
end

-- Cria (old = nil) ou renomeia.
local function save(player: Player, raw: string, old: string?)
	local profile = DataService.getProfile(player)
	if not profile or busy[player] then
		return
	end
	local name, err = FolderLogic.clean(raw)
	if not name then
		finish(player, profile, nil, err)
		return
	end
	busy[player] = true
	local filtered = BrandService._filter(name, player.UserId)
	busy[player] = nil
	if DataService.getProfile(player) ~= profile then
		return -- saiu enquanto o filtro respondia
	end
	if filtered ~= name then
		finish(player, profile, nil, if filtered == nil then "filterFail" else "filtered")
		return
	end
	local folders = profile.settings.folders or {}
	finish(player, profile, folders, FolderLogic.save(folders, old, name))
end

function FolderService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		state.folders = profile and profile.settings.folders or {}
	end)
end

function FolderService.start()
	SecurityService.listen("SaveFolder", {
		capacity = 3,
		perSecond = 0.5,
		validate = function(raw: any, old: any, ...)
			return select("#", ...) == 0
				and Validate.string(raw, 120)
				and (old == nil or Validate.string(old, 120))
		end,
	}, save)
	SecurityService.listen("RemoveFolder", {
		capacity = 4,
		perSecond = 1,
		validate = function(name: any, ...)
			return select("#", ...) == 0 and Validate.string(name, 120)
		end,
	}, function(player: Player, name: string)
		local profile = DataService.getProfile(player)
		local folders = profile and profile.settings.folders
		if folders and FolderLogic.remove(folders, name) then
			finish(player, profile, folders)
		end
	end)
	SecurityService.listen("ToggleFolderItem", {
		capacity = 8,
		perSecond = 4,
		validate = function(name: any, itemId: any, ...)
			return select("#", ...) == 0
				and Validate.string(name, 120)
				and Validate.identifier(itemId, 40)
		end,
	}, function(player: Player, name: string, itemId: string)
		local profile = DataService.getProfile(player)
		local folders = profile and profile.settings.folders
		if folders and Catalog.get(itemId) then
			finish(player, profile, folders, FolderLogic.toggle(folders, name, itemId))
		end
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		busy[player] = nil
	end)
end

return FolderService
