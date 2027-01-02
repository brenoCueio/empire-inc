--!strict
--[[
	FuelController: posto de combustível no aparelho. O aviso "Ver posto" na
	bomba ou no tanque abre o painel (tanque, baias, compra do fornecedor), e um
	visor sobre a bomba sobe os litros e o valor enquanto o carro abastece.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Fuel = require(ReplicatedStorage.Shared.Config.Fuel)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local PromptText = require(ReplicatedStorage.Shared.Logic.PromptText)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local Theme = require(script.Parent.Parent.UI.Theme)

local FuelController = {}

local player = Players.LocalPlayer
local panel: Frame
local title: TextLabel
local info: TextLabel
local close: TextButton
local warning: TextLabel
local options: { [number]: TextButton } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function render()
	local state = ClientState.get() :: any
	local fuel = state and state.fuel
	if not fuel then
		return
	end
	title.Text = t("fuel.title")
	close.Text = t("common.close")
	local locale = ClientState.locale()
	local lines = {
		t("fuel.tank", {
			l = Format.integer(fuel.l or 0, locale),
			cap = Format.integer(fuel.capacity or 0, locale),
		}),
		t("fuel.bays", { ok = fuel.working or 0, total = fuel.bays or 0 }),
		t("fuel.price", { price = money(Fuel.PRICE), cost = Format.unitMoney(Fuel.COST, locale) }),
	}
	for _, o in fuel.way or {} do
		table.insert(lines, t("fuel.way", { l = Format.integer(o.l, locale), s = o.eta }))
	end
	if (fuel.n or 0) > 0 then
		table.insert(
			lines,
			t("fuel.total", {
				n = Format.integer(fuel.n, locale),
				amount = money(fuel.r),
				profit = money(fuel.r - fuel.c),
			})
		)
	end
	info.Text = table.concat(lines, "\n")
	local problem = fuel.missing
	if not problem and (fuel.l or 0) < Fuel.MIN_LITERS and #(fuel.way or {}) == 0 then
		problem = "empty"
	end
	warning.Visible = problem ~= nil
	warning.Text = if problem then t(`notify.fuel.{problem}`) else ""
	local coming = 0
	for _, o in fuel.way or {} do
		coming += o.l
	end
	for liters, b in options do
		b.Text = t("fuel.buy", {
			l = Format.integer(liters, locale),
			cost = money(math.floor(liters * Fuel.COST + 0.5)),
		})
		-- Não cabe: apagado, e o toque explica (o servidor responde).
		local fits = (fuel.l or 0) + coming + liters <= (fuel.capacity or 0)
		b.BackgroundColor3 = if fits then Theme.colors.action else Theme.colors.panelLight
	end
end

function FuelController.open()
	render()
	panel.Visible = true
end

local function decorate(model: Instance)
	local itemId = model:GetAttribute("ItemId")
	if
		not model:IsA("Model")
		or type(itemId) ~= "string"
		or not (Fuel.PUMPS[itemId] or Fuel.TANKS[itemId])
	then
		return
	end
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not anchor or anchor:FindFirstChild("Fuel") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Fuel"
	PromptText.set(prompt, "fuel.open", "fuel.title")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	prompt.Triggered:Connect(function()
		if Mode.get() == "play" then
			FuelController.open()
		end
	end)
end

local watched: Instance? = nil
local added: RBXScriptConnection? = nil
local function watch()
	local items = Territory.items()
	if items == watched then
		return
	end
	if added then
		added:Disconnect()
		added = nil
	end
	watched = items
	if items then
		for _, model in items:GetChildren() do
			decorate(model)
		end
		added = items.ChildAdded:Connect(function(model)
			task.defer(decorate, model)
		end)
	end
end

-- Visor da bomba: sobe de 0 até o pedido no tempo do abastecimento.
local function gauge(model: Instance)
	local serial = 0
	local function run()
		local liters = model:GetAttribute("FuelLiters") :: number?
		local seconds = model:GetAttribute("FuelDur") :: number?
		local since = model:GetAttribute("FuelAt") :: number?
		local anchor = model:IsA("Model")
			and (model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart"))
		if not liters or not seconds or not since or not anchor then
			return
		end
		serial += 1
		local mine = serial
		-- Chegou pelo streaming depois de abastecer: não repete a cena.
		if Workspace:GetServerTimeNow() - since > seconds then
			return
		end
		local old = anchor:FindFirstChild("FuelGauge")
		if old then
			old:Destroy()
		end
		local gui = Instance.new("BillboardGui")
		gui.Name = "FuelGauge"
		gui.Size = UDim2.fromOffset(120, 34)
		gui.StudsOffsetWorldSpace = Vector3.new(0, 6.5, 0)
		gui.MaxDistance = 90
		gui.LightInfluence = 0
		local box = Instance.new("Frame")
		box.Size = UDim2.fromScale(1, 1)
		box.BackgroundColor3 = Theme.colors.background
		box.BackgroundTransparency = 0.15
		Theme.corner(box, 8)
		box.Parent = gui
		local text = Theme.label(box, "Text", 15, Theme.fonts.bold, Theme.colors.gold)
		text.Size = UDim2.new(1, 0, 1, -6)
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.fromScale(0, 1)
		bar.Size = UDim2.fromOffset(0, 5)
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Theme.colors.positive
		bar.Parent = box
		gui.Parent = anchor
		task.spawn(function()
			local done = 0
			while gui.Parent and mine == serial and done < 1 do
				done = math.clamp((Workspace:GetServerTimeNow() - since) / seconds, 0, 1)
				local l = math.floor(liters * done)
				text.Text = t("fuel.pump", { l = l, amount = money(l * Fuel.PRICE) })
				bar.Size = UDim2.new(done, 0, 0, 5)
				task.wait(0.1)
			end
			task.wait(Fuel.PAY_SECONDS + 1)
			gui:Destroy()
		end)
	end
	model:GetAttributeChangedSignal("FuelAt"):Connect(run)
	run()
end

function FuelController.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EmpireFuel"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")
	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(340, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = Theme.colors.background
	panel.Visible = false
	Theme.corner(panel, 14)
	Theme.stroke(panel)
	Theme.padding(panel, 12)
	panel.Parent = gui
	Modal.needsMouse(panel)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = panel
	title = Theme.label(panel, "Title", 18, Theme.fonts.title, Theme.colors.gold)
	title.LayoutOrder = 1
	title.Size = UDim2.new(1, 0, 0, 24)
	info = Theme.label(panel, "Info", 14, Theme.fonts.body, Theme.colors.text)
	info.LayoutOrder = 2
	info.Size = UDim2.fromScale(1, 0)
	info.AutomaticSize = Enum.AutomaticSize.Y
	info.TextWrapped = true
	info.TextXAlignment = Enum.TextXAlignment.Left
	warning = Theme.label(panel, "Warning", 14, Theme.fonts.bold, Theme.colors.negative)
	warning.LayoutOrder = 3
	warning.Size = UDim2.fromScale(1, 0)
	warning.AutomaticSize = Enum.AutomaticSize.Y
	warning.TextWrapped = true
	warning.TextXAlignment = Enum.TextXAlignment.Left
	for i, liters in Fuel.ORDERS do
		local b = Theme.button(panel, `Buy_{liters}`, Theme.colors.action)
		b.LayoutOrder = 3 + i
		b.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
		b.TextSize = 15
		Theme.onPress(b, function()
			Net.fire("BuyFuel", liters)
		end)
		options[liters] = b
	end
	close = Theme.button(panel, "Close", Theme.colors.panelLight)
	close.LayoutOrder = 9
	close.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	Theme.onPress(close, function()
		panel.Visible = false
	end)
end

function FuelController.start()
	for _, model in CollectionService:GetTagged(Fuel.TAG) do
		gauge(model)
	end
	CollectionService:GetInstanceAddedSignal(Fuel.TAG):Connect(gauge)
	ClientState.subscribe(function()
		watch()
		if panel.Visible then
			render()
		end
	end)
	Mode.subscribe(function(mode)
		if mode ~= "play" then
			panel.Visible = false
		end
	end)
	-- O terreno pode chegar depois, pelo streaming.
	task.spawn(function()
		while true do
			task.wait(3)
			watch()
		end
	end)
end

return FuelController
