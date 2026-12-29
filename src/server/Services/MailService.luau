--!strict
--[[
	MailService: prêmios enviados por um administrador a um jogador, online
	ou não, em qualquer servidor (V50, P4).

	Correio por jogador no DataStore. O servidor que tem o perfil (trava de
	sessão) entrega: marca o envio no perfil e entrega no mesmo passo, salva,
	e só então tira do correio. Se cair no meio, a marca impede a repetição.
]]

local Players = game:GetService("Players")

local DataService = require(script.Parent.DataService)
local LiveOpsService = require(script.Parent.LiveOpsService)
local RewardService = require(script.Parent.RewardService)

local MailService = {}

local EVERY = 90
local MAX_WAITING = 20

local busy: { [Player]: boolean } = {}
local checkedAt: { [Player]: number } = {}

export type Letter = { id: string, r: { any }, m: string, by: string, t: number }

-- "full" = correio do jogador cheio.
function MailService.send(userId: number, letter: Letter): "ok" | "full" | "error"
	local full = false
	local ok = LiveOpsService.store():update(`mail_{userId}`, function(old: any)
		local list = if type(old) == "table" then old else {}
		full = #list >= MAX_WAITING
		if full then
			return nil
		end
		table.insert(list, letter)
		return list
	end)
	if full then
		return "full"
	elseif not ok then
		return "error"
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		task.spawn(MailService.check, player)
	end
	return "ok"
end

function MailService.check(player: Player)
	local profile = DataService.getProfile(player)
	if busy[player] or not profile or DataService.inSandbox(player) then
		return
	end
	busy[player] = true
	checkedAt[player] = os.clock()
	local key = `mail_{player.UserId}`
	local ok, list = LiveOpsService.store():get(key)
	if ok and type(list) == "table" and #list > 0 and DataService.getProfile(player) == profile then
		local state = RewardService.state(profile)
		state.used = state.used or {}
		local done: { [string]: boolean } = {}
		for _, letter in list do
			local mark = "#" .. letter.id
			if not state.used[mark] then
				state.used[mark] = { n = 1, t = os.time() }
				RewardService.grant(player, "admin", letter.r, `mail_{letter.id}`, letter.by)
			end
			done[letter.id] = true
		end
		if DataService.saveNow(player.UserId) then
			local cleared = LiveOpsService.store():update(key, function(old: any)
				local left = {}
				for _, letter in if type(old) == "table" then old else {} do
					if not done[letter.id] then
						table.insert(left, letter)
					end
				end
				return left
			end)
			if cleared then
				for id in done do
					state.used["#" .. id] = nil
				end
			end
		end
	end
	busy[player] = nil
end

function MailService.init()
	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
		checkedAt[player] = nil
	end)
end

function MailService.start()
	while true do
		task.wait(5)
		for _, player in Players:GetPlayers() do
			if os.clock() - (checkedAt[player] or -math.huge) >= EVERY then
				local ok, err = pcall(MailService.check, player)
				if not ok then
					busy[player] = nil
					warn(`[Mail] {player.UserId}: {err}`)
				end
			end
		end
	end
end

return MailService
