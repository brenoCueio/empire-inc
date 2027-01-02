--!strict
--[[
	CupController: copos de açaí na mão dos clientes e a montagem no balcão.

	- Cliente: o atributo Cup traz o pedido (RecipeLogic.code) e o copo é montado
	  em camadas (Build/CupBuild), soldado à mão direita. Perto sai completo, com
	  a marca; de longe, 4 peças; além de FAR, nada.
	- Estação: Making + MakingAt mostram o copo sendo montado etapa por etapa
	  (copo, açaí, creme, complementos, coberturas, colher) sobre o tampo.
	Só desenho neste aparelho: estoque e dinheiro são do servidor.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CupBuild = require(ReplicatedStorage.Shared.Build.CupBuild)
local Store = require(ReplicatedStorage.Shared.Config.Store)

local CupController = {}

local NEAR, FAR = 26, 60
local CHECK_EVERY = 0.3
local STEP_SECONDS = 0.55
-- Máximo de copos completos ao mesmo tempo (o resto usa a versão simples).
local FULL_MAX = 16

local RBX = {
	Instance = Instance,
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
}

type Held = { sig: string, folder: Folder }
local held: { [Model]: Held } = {}
local making: { [Model]: { at: number, step: number, folder: Folder } } = {}

local function drop(model: Model)
	local h = held[model]
	if h then
		h.folder:Destroy()
		held[model] = nil
	end
end

-- Ponto da mão já na pose de segurar (CharacterController.holdCup): ombro 20°
-- e cotovelo 70° deixam a palma a 90°, então o copo desfaz esse giro.
local PALM = CFrame.Angles(math.rad(-90), 0, 0)

local function hold(model: Model, root: BasePart, look: CupBuild.Look, simple: boolean): Folder?
	local hand = model:FindFirstChild("RightHand")
	local anchor: BasePart
	local cf: CFrame
	local h = CupBuild.height(look)
	if hand and hand:IsA("BasePart") then
		anchor = hand
		cf = hand.CFrame * CFrame.new(0, -hand.Size.Y * 0.6, 0) * PALM * CFrame.new(0, -h / 2, 0)
	else
		-- Boneco simples da multidão: braço de uma peça, copo na frente do corpo.
		anchor = root
		cf = root.CFrame * CFrame.new(0.7, -0.3, -0.8)
	end
	local folder = Instance.new("Folder")
	folder.Name = "EmpireCup"
	for _, p in CupBuild.parts(RBX, look, cf, nil, simple) do
		p.Anchored = false
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = anchor
		weld.Part1 = p
		weld.Parent = p
		p.Parent = folder
	end
	folder.Parent = model
	return folder
end

local function customers(eye: Vector3)
	local seen: { [Model]: boolean } = {}
	local near = {}
	for _, root in CollectionService:GetTagged("EmpireWalker") do
		local model = root.Parent
		if model and model:IsA("Model") and root:IsA("BasePart") then
			local code = model:GetAttribute("Cup")
			local d = (root.Position - eye).Magnitude
			if type(code) == "string" and d <= FAR then
				table.insert(near, { model = model, root = root, code = code, d = d })
			end
		end
	end
	table.sort(near, function(a, b)
		return a.d < b.d
	end)
	for i, c in near do
		local simple = c.d > NEAR or i > FULL_MAX
		local sig = `{c.code}{if simple then "-" else "+"}`
		seen[c.model] = true
		local h = held[c.model]
		if not h or h.sig ~= sig then
			drop(c.model)
			local look = CupBuild.decode(c.code)
			local folder = look and hold(c.model, c.root, look, simple)
			if folder then
				held[c.model] = { sig = sig, folder = folder }
			end
		end
	end
	for model in held do
		if not seen[model] then
			drop(model)
		end
	end
end

local function finish(model: Model)
	local m = making[model]
	if m then
		m.folder:Destroy()
		making[model] = nil
	end
end

local function station(model: Model, eye: Vector3, now: number)
	local code, at = model:GetAttribute("Making"), model:GetAttribute("MakingAt")
	local root = model.PrimaryPart
	local top = model:FindFirstChild("Top")
	if
		type(code) ~= "string"
		or type(at) ~= "number"
		or not root
		or not (top and top:IsA("BasePart"))
		or (root.Position - eye).Magnitude > NEAR * 2
	then
		finish(model)
		return
	end
	local step = math.floor((now - at) / STEP_SECONDS) + 1
	if step < 1 or step > CupBuild.STEPS + 1 then
		finish(model)
		return
	end
	step = math.min(step, CupBuild.STEPS)
	local m = making[model]
	if m and m.at == at and m.step == step then
		return
	end
	finish(model)
	local look = CupBuild.decode(code)
	if not look then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EmpireCupMaking"
	-- Na beirada da frente do tampo, com a marca virada para o cliente.
	local cf = top.CFrame
		* CFrame.new(0, top.Size.Y / 2, top.Size.Z / 2 - 0.45)
		* CFrame.Angles(0, math.pi, 0)
	for _, p in CupBuild.parts(RBX, look, cf, step) do
		p.Parent = folder
	end
	folder.Parent = Workspace
	making[model] = { at = at, step = step, folder = folder }
end

-- Estações do terreno (a etiqueta é posta pelo servidor quando há montagem).
local function stations(eye: Vector3)
	local now = Workspace:GetServerTimeNow()
	local seen: { [Model]: boolean } = {}
	for _, model in CollectionService:GetTagged(Store.CUP_TAG) do
		if model:IsA("Model") then
			seen[model] = true
			pcall(station, model, eye, now)
		end
	end
	for model in making do
		if not seen[model] then
			finish(model)
		end
	end
end

function CupController.start()
	while true do
		task.wait(CHECK_EVERY)
		local camera = Workspace.CurrentCamera
		if camera then
			local eye = camera.CFrame.Position
			pcall(customers, eye)
			stations(eye)
		end
	end
end

return CupController
