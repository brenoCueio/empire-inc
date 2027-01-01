--!strict
--[[
	CheckoutController: o atendimento no caixa, só desenho (realismo R1).

	O servidor marca no modelo do caixa (ver ShopService.checkoutShow):
	- Scan = "produto:unidades;...", ScanAt = hora do servidor, ScanDur =
	  segundos de atendimento: os produtos aparecem no fim da esteira, andam
	  até o leitor (bipe e luz), e vão para a sacola do ensacador;
	- Paid = valor e PaidAt: o monitor mostra o total e pisca.
	Dinheiro, estoque e cesto não passam por aqui. Só caixas a até NEAR studs
	da câmera animam; o resto só atualiza o monitor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local GoodsBuild = require(ReplicatedStorage.Shared.Build.GoodsBuild)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local ClientState = require(script.Parent.Parent.ClientState)
local SoundController = require(script.Parent.SoundController)

local CheckoutController = {}

local NEAR = 80
local MAX_UNITS = 8

local RBX = {
	Instance = Instance,
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
}

-- Caixa com esteira e os de autoatendimento (sem esteira só a tela muda).
local ANIMATED = { checkout = true, self_checkout = true, self_kiosk = true }

local SCREEN_IDLE = Color3.fromRGB(120, 255, 170)
local SCREEN_PAID = Color3.fromRGB(255, 230, 90)

type Lane = { model: Model, token: number, conns: { RBXScriptConnection } }
local lanes: { [Model]: Lane } = {}

local function near(model: Model): boolean
	local camera = Workspace.CurrentCamera
	local root = model.PrimaryPart
	return camera ~= nil
		and root ~= nil
		and (root.Position - camera.CFrame.Position).Magnitude <= NEAR
end

local function screen(model: Model): TextLabel?
	local display = model:FindFirstChild("Display") or model:FindFirstChild("Screen")
	local gui = display and display:FindFirstChild("Total")
	if display and not gui and model:GetAttribute("ItemId") ~= "checkout" then
		-- Autoatendimento: a tela é virada para o cliente (frente +Z).
		local made = Instance.new("SurfaceGui")
		made.Name = "Total"
		made.Face = Enum.NormalId.Back
		made.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		made.PixelsPerStud = 50
		local text = Instance.new("TextLabel")
		text.Name = "Text"
		text.BackgroundColor3 = Color3.fromRGB(16, 24, 40)
		text.BackgroundTransparency = 0.15
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.GothamBold
		text.TextScaled = true
		text.Text = ""
		text.Parent = made
		made.Parent = display
		gui = made
	end
	local label = gui and gui:FindFirstChild("Text")
	return if label and label:IsA("TextLabel") then label else nil
end

local function parse(items: string): { string }
	local out = {}
	for chunk in string.gmatch(items, "[^;]+") do
		local id, u = string.match(chunk, "^([^:]+):(%d+)$")
		if id and u then
			for _ = 1, tonumber(u) :: number do
				if #out < MAX_UNITS then
					table.insert(out, id)
				end
			end
		end
	end
	return out
end

local function tweenTo(p: BasePart, cf: CFrame, time: number)
	local t = TweenService:Create(p, TweenInfo.new(time, Enum.EasingStyle.Linear), { CFrame = cf })
	t:Play()
	-- Peças filhas (tampa, faixa) acompanham o corpo.
	for _, child in p:GetChildren() do
		if child:IsA("BasePart") then
			local offset = p.CFrame:ToObjectSpace(child.CFrame)
			TweenService
				:Create(
					child,
					TweenInfo.new(time, Enum.EasingStyle.Linear),
					{ CFrame = cf * offset }
				)
				:Play()
		end
	end
end

local function flash(model: Model)
	local line = model:FindFirstChild("ScanLine")
	if line and line:IsA("BasePart") then
		local base = line.Color
		line.Color = Color3.fromRGB(255, 255, 255)
		task.delay(0.12, function()
			line.Color = base
		end)
	end
end

-- Passa os produtos: fim da esteira -> leitor -> sacola, dentro de ScanDur.
local function play(lane: Lane)
	local model = lane.model
	lane.token += 1
	local token = lane.token
	local items = model:GetAttribute("Scan")
	local at = model:GetAttribute("ScanAt")
	local dur = model:GetAttribute("ScanDur")
	if type(items) ~= "string" or type(at) ~= "number" or type(dur) ~= "number" then
		return
	end
	local label = screen(model)
	local units = parse(items)
	if label then
		label.TextColor3 = SCREEN_IDLE
		label.Text = if #units > 0 then `0/{#units}` else "$0,00"
	end
	local belt = model:FindFirstChild("Belt")
	local glass = model:FindFirstChild("ScanGlass")
	local bag = model:FindFirstChild("Bag")
	if
		not near(model)
		or #units == 0
		or not (belt and belt:IsA("BasePart"))
		or not (glass and glass:IsA("BasePart"))
		or not (bag and bag:IsA("BasePart"))
	then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "OnBelt"
	folder.Parent = model
	local up = belt.CFrame.UpVector
	local startCf = belt.CFrame * CFrame.new(belt.Size.X / 2 - 0.4, belt.Size.Y / 2, 0)
	local scanCf = glass.CFrame * CFrame.new(0, glass.Size.Y / 2, 0)
	local bagCf = bag.CFrame * CFrame.new(0, bag.Size.Y / 2 - 0.3, 0)
	-- Já passou parte do tempo (entrou perto no meio do atendimento)?
	local elapsed = Workspace:GetServerTimeNow() - at
	local step = math.max(0.35, (dur * 0.85) / #units)
	local slot = { x = 0, y = 0, z = 0, w = 0.4, h = 0.55, d = 0.4, section = 1 }
	for k, id in units do
		local due = (k - 1) * step - elapsed
		if due > -step then
			task.delay(math.max(0, due), function()
				if lane.token ~= token or not model.Parent then
					return
				end
				local product = Products.get(id)
				local ok, body = pcall(GoodsBuild.unit, RBX, product, slot, startCf)
				if not ok or not body then
					return
				end
				body.Parent = folder
				-- Mesma pose relativa (centro acima da superfície) em cada parada.
				local offset = startCf:ToObjectSpace(body.CFrame)
				local travel = step * 0.6
				tweenTo(body, scanCf * offset, travel)
				task.delay(travel, function()
					if lane.token ~= token then
						return
					end
					flash(model)
					SoundController.play("scan", glass.Position)
					local shown = screen(model)
					if shown then
						shown.Text = `{k}/{#units}`
					end
					tweenTo(body, (bagCf + up * 0.1) * offset, math.min(0.35, step * 0.35))
					task.delay(math.min(0.4, step * 0.4), function()
						body:Destroy()
					end)
				end)
			end)
		end
	end
	task.delay(math.max(0, dur - elapsed) + 1.5, function()
		folder:Destroy()
	end)
end

local function paid(lane: Lane)
	local model = lane.model
	local amount = model:GetAttribute("Paid")
	local label = screen(model)
	if not label or type(amount) ~= "number" or amount <= 0 then
		return
	end
	label.Text = Format.money(amount, ClientState.locale())
	label.TextColor3 = SCREEN_PAID
	local at = model:GetAttribute("PaidAt")
	task.delay(4, function()
		if model:GetAttribute("PaidAt") == at then
			label.TextColor3 = SCREEN_IDLE
		end
	end)
end

local function track(model: Instance)
	if
		not model:IsA("Model")
		or lanes[model]
		or not ANIMATED[model:GetAttribute("ItemId") :: any]
	then
		return
	end
	local lane: Lane = { model = model, token = 0, conns = {} }
	lanes[model] = lane
	table.insert(
		lane.conns,
		model:GetAttributeChangedSignal("ScanAt"):Connect(function()
			pcall(play, lane)
		end)
	)
	table.insert(
		lane.conns,
		model:GetAttributeChangedSignal("PaidAt"):Connect(function()
			pcall(paid, lane)
		end)
	)
	table.insert(
		lane.conns,
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(Workspace) then
				for _, c in lane.conns do
					c:Disconnect()
				end
				lanes[model] = nil
			end
		end)
	)
end

function CheckoutController.start()
	for _, d in Workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("ItemId") ~= nil then
			track(d)
		end
	end
	Workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			task.defer(track, d)
		end
	end)
end

return CheckoutController
