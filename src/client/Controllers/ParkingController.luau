--!strict
--[[
	ParkingController: painel do estacionamento pago. Abre pelo aviso "Configurar"
	no parquímetro ou no totem do próprio terreno e mostra quem paga, a tarifa,
	o que falta para cobrar e quanto já entrou. O servidor valida a escolha.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PaidParking = require(ReplicatedStorage.Shared.Config.PaidParking)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local PiecePrompt = require(script.Parent.Parent.PiecePrompt)
local Theme = require(script.Parent.Parent.UI.Theme)

local ParkingController = {}

local player = Players.LocalPlayer
local panel: Frame
local title: TextLabel
local info: TextLabel
local close: TextButton
local options: { [string]: TextButton } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function render()
	local state = ClientState.get() :: any
	local lot = state and state.parking
	if not lot then
		return
	end
	title.Text = t("parking.title")
	close.Text = t("common.close")
	local function money(n: number): string
		return Format.money(n, ClientState.locale())
	end
	local lines = {
		t("parking.fee", {
			base = money(PaidParking.BASE),
			minute = money(PaidParking.PER_MINUTE),
			max = money(PaidParking.MAX),
		}),
		t("parking.covered", { spots = lot.spots, covered = lot.covered }),
	}
	if lot.missing then
		table.insert(lines, t(`notify.parking.{lot.missing}`))
	elseif lot.mode ~= "free" then
		table.insert(lines, t("parking.today", { n = lot.paid, amount = money(lot.earned) }))
		table.insert(lines, t("parking.inside", { n = lot.inside }))
	end
	info.Text = table.concat(lines, "\n")
	info.TextColor3 = if lot.missing then Theme.colors.negative else Theme.colors.text
	for mode, b in options do
		b.Text = t(`parking.mode.{mode}`)
		b.BackgroundColor3 = if mode == lot.mode
			then Theme.colors.action
			else Theme.colors.panelLight
	end
end

function ParkingController.open()
	render()
	panel.Visible = true
end

function ParkingController.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EmpireParking"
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
	for i, mode in PaidParking.MODES do
		local b = Theme.button(panel, `Mode_{mode}`, Theme.colors.panelLight)
		b.LayoutOrder = 2 + i
		b.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
		b.TextSize = 15
		Theme.onPress(b, function()
			Net.fire("SetParkingMode", mode)
		end)
		options[mode] = b
	end
	close = Theme.button(panel, "Close", Theme.colors.panelLight)
	close.LayoutOrder = 9
	close.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	Theme.onPress(close, function()
		panel.Visible = false
	end)
end

function ParkingController.start()
	ClientState.subscribe(function()
		if panel.Visible then
			render()
		end
	end)
	Mode.subscribe(function(mode)
		if mode ~= "play" then
			panel.Visible = false
		end
	end)
	PiecePrompt.start({
		name = "ParkingPrompt",
		action = "parking.configure",
		object = "parking.title",
		accepts = function(itemId)
			return PaidParking.METERS[itemId] ~= nil
		end,
		open = ParkingController.open,
	})
end

return ParkingController
