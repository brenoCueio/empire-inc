--!strict
--[[
	StateService: envia ao cliente só o que a interface precisa (ClientState),
	agrupando mudanças a cada STATE_SYNC_INTERVAL para economizar rede.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local GameConfig = require(ReplicatedStorage.Shared.Config.Game)
local Types = require(ReplicatedStorage.Shared.Types)
local NetService = require(script.Parent.NetService)
local DataService = require(script.Parent.DataService)
local SecurityService = require(script.Parent.SecurityService)

local StateService = {}

local dirty: { [Player]: boolean } = {}

local function build(player: Player): Types.ClientState?
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end
	local businesses = {}
	for id, b in profile.businesses do
		businesses[id] = { cash = b.cash, revenue = b.revenue, expenses = b.expenses }
	end
	return {
		environment = DataService.environment,
		locale = profile.settings.locale or GameConfig.DEFAULT_LOCALE,
		personalCash = profile.personal.cash,
		diamonds = profile.personal.diamonds,
		devTools = Environment.devToolsAllowed(DataService.environment),
		businesses = businesses,
	}
end

local function push(player: Player)
	local state = build(player)
	if state then
		NetService.get("StateSync"):FireClient(player, state)
	end
end

function StateService.init()
	Players.PlayerRemoving:Connect(function(player)
		dirty[player] = nil
	end)
end

function StateService.start()
	DataService.onProfileLoaded(function(player)
		push(player)
	end)
	SecurityService.listen("RequestState", {
		capacity = 3,
		perSecond = 0.5,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, function(player)
		push(player)
	end)
	task.spawn(function()
		while true do
			task.wait(GameConfig.STATE_SYNC_INTERVAL)
			for player in dirty do
				dirty[player] = nil
				push(player)
			end
		end
	end)
end

function StateService.markDirty(player: Player)
	dirty[player] = true
end

return StateService
