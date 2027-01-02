--!strict
--[[
	PiecePrompt: aviso de interação (E) nas peças do próprio terreno, para abrir
	um painel. Usado pelo posto, pelo drive-thru e pelo estacionamento pago.

	Com StreamingEnabled o modelo chega vazio e as partes vêm depois, podendo
	sair e voltar quando o jogador se afasta. O aviso mora numa parte, então
	cada parte que chega tenta de novo, e uma conferência a cada poucos segundos
	cobre o que escapar.
]]

local PromptText = require(game:GetService("ReplicatedStorage").Shared.Logic.PromptText)
local ClientState = require(script.Parent.ClientState)
local Mode = require(script.Parent.Mode)
local Territory = require(script.Parent.Territory)

local PiecePrompt = {}

export type Spec = {
	name: string, -- nome do aviso na parte
	action: string, -- chaves de texto (Strings)
	object: string,
	accepts: (itemId: string) -> boolean,
	open: () -> (),
}

PiecePrompt.DISTANCE = 10
PiecePrompt.SWEEP_SECONDS = 3

-- Devolve a função que confere o terreno agora (start já a chama sozinho).
function PiecePrompt.start(spec: Spec): () -> ()
	local pieces: { [Instance]: RBXScriptConnection } = {}
	local folder: Instance? = nil
	local links: { RBXScriptConnection } = {}

	local function hang(model: Instance)
		if model:FindFirstChild(spec.name, true) then
			return
		end
		local anchor = (model :: Model).PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
		if not anchor then
			return -- as partes ainda não chegaram
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = spec.name
		PromptText.set(prompt, spec.action, spec.object)
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.MaxActivationDistance = PiecePrompt.DISTANCE
		prompt.RequiresLineOfSight = false
		prompt.Parent = anchor
		prompt.Triggered:Connect(function()
			if Mode.get() == "play" then
				spec.open()
			end
		end)
	end

	local function track(model: Instance)
		local itemId = model:GetAttribute("ItemId")
		if
			pieces[model]
			or model.Parent ~= folder
			or not model:IsA("Model")
			or type(itemId) ~= "string"
			or not spec.accepts(itemId)
		then
			return
		end
		pieces[model] = model.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") then
				task.defer(hang, model)
			end
		end)
		hang(model)
	end

	local function forget(model: Instance)
		if pieces[model] then
			pieces[model]:Disconnect()
			pieces[model] = nil
		end
	end

	local function check()
		local items = Territory.items()
		if items ~= folder then
			for _, link in links do
				link:Disconnect()
			end
			table.clear(links)
			for model in table.clone(pieces) do
				forget(model)
			end
			folder = items
			if items then
				for _, model in items:GetChildren() do
					track(model)
				end
				table.insert(
					links,
					items.ChildAdded:Connect(function(model)
						task.defer(track, model)
					end)
				)
				table.insert(links, items.ChildRemoved:Connect(forget))
			end
		end
		for model in pieces do
			hang(model)
		end
	end

	ClientState.subscribe(check)
	task.spawn(function()
		while true do
			check()
			task.wait(PiecePrompt.SWEEP_SECONDS)
		end
	end)
	return check
end

return PiecePrompt
