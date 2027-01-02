--!strict
--[[
	DriveThruController: painel do drive-thru. O aviso "Ver drive-thru" no totem
	ou nas janelas mostra se está recebendo carros ou o que falta, o tamanho da
	fila, o cardápio, as vendas e o botão de abrir ou fechar.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DriveThru = require(ReplicatedStorage.Shared.Config.DriveThru)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local PromptText = require(ReplicatedStorage.Shared.Logic.PromptText)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local Theme = require(script.Parent.Parent.UI.Theme)

local DriveThruController = {}

local player = Players.LocalPlayer
local panel: Frame
local title: TextLabel
local info: TextLabel
local close: TextButton
local status: TextLabel
local toggle: TextButton

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function render()
	local state = ClientState.get() :: any
	local drive = state and state.drive
	if not drive then
		return
	end
	local locale = ClientState.locale()
	title.Text = t("drive.title")
	close.Text = t("common.close")
	local missing = drive.missing
	status.Text = t(if missing then `drive.why.{missing}` else "drive.state.ok")
	status.TextColor3 = if missing then Theme.colors.negative else Theme.colors.positive
	local lines = {
		t("drive.queue", { n = drive.queue }),
		t("drive.menu", { n = drive.menu }),
	}
	if drive.menu < drive.full then
		table.insert(lines, t("drive.few", { full = drive.full }))
	end
	table.insert(
		lines,
		t("drive.total", {
			n = Format.integer(drive.n, locale),
			amount = Format.money(drive.r, locale),
		})
	)
	info.Text = table.concat(lines, "\n")
	toggle.Text = t(if drive.off then "drive.button.open" else "drive.button.close")
	toggle.BackgroundColor3 = if drive.off then Theme.colors.action else Theme.colors.panelLight
end

function DriveThruController.open()
	render()
	panel.Visible = true
end

local function decorate(model: Instance)
	local itemId = model:GetAttribute("ItemId")
	if not model:IsA("Model") or type(itemId) ~= "string" or not DriveThru.STAGES[itemId] then
		return
	end
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not anchor or anchor:FindFirstChild("DriveThru") then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "DriveThru"
	PromptText.set(prompt, "drive.open", "drive.title")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	prompt.Triggered:Connect(function()
		if Mode.get() == "play" then
			DriveThruController.open()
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

function DriveThruController.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EmpireDriveThru"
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
	local function line(name: string, order: number, font: Enum.Font): TextLabel
		local label = Theme.label(panel, name, 14, font, Theme.colors.text)
		label.LayoutOrder = order
		label.Size = UDim2.fromScale(1, 0)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.TextWrapped = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		return label
	end
	status = line("Status", 2, Theme.fonts.bold)
	info = line("Info", 3, Theme.fonts.body)
	toggle = Theme.button(panel, "Toggle", Theme.colors.action)
	toggle.LayoutOrder = 4
	toggle.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	Theme.onPress(toggle, function()
		Net.fire("DriveThruOpen")
	end)
	close = Theme.button(panel, "Close", Theme.colors.panelLight)
	close.LayoutOrder = 9
	close.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	Theme.onPress(close, function()
		panel.Visible = false
	end)
end

function DriveThruController.start()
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

return DriveThruController
