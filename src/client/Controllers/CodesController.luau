--!strict
--[[
	CodesController: painel "Resgatar código" (botão 🎟 do HUD). Só envia o
	texto digitado (RedeemCode); quem decide se vale é o servidor.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)

local CodesController = {}

local panel: Frame
local title: TextLabel
local box: TextBox
local redeem: TextButton
local close: TextButton

local function t(key: string): string
	return Strings.get(key, ClientState.locale())
end

local function render()
	title.Text = t("codes.title")
	box.PlaceholderText = t("codes.placeholder")
	redeem.Text = t("codes.redeem")
	close.Text = "X"
end

local function toggle()
	panel.Visible = not panel.Visible
	if panel.Visible then
		render()
	end
	HudController.setFocus(panel.Visible)
end

function CodesController.init()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EmpireCodes"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.45)
	panel.Size = UDim2.fromOffset(380, 170)
	panel.BackgroundColor3 = Theme.colors.background
	panel.Visible = false
	Theme.corner(panel, 16)
	Theme.stroke(panel)
	Theme.padding(panel, 14)
	panel.Parent = gui
	title = Theme.label(panel, "Title", 20, Theme.fonts.title, Theme.colors.gold)
	title.Size = UDim2.new(1, -50, 0, 30)
	close = Theme.button(panel, "Close", Theme.colors.panelLight)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(44, 44)
	close.Activated:Connect(toggle)
	box = Instance.new("TextBox")
	box.Name = "Code"
	box.Position = UDim2.fromOffset(0, 52)
	box.Size = UDim2.new(1, 0, 0, 40)
	box.BackgroundColor3 = Theme.colors.panel
	box.TextColor3 = Theme.colors.text
	box.PlaceholderColor3 = Theme.colors.textMuted
	box.Font = Theme.fonts.bold
	box.TextSize = 18
	box.Text = ""
	box.ClearTextOnFocus = false
	Theme.corner(box, 8)
	box.Parent = panel
	redeem = Theme.button(panel, "Redeem", Theme.colors.action)
	redeem.AnchorPoint = Vector2.new(0, 1)
	redeem.Position = UDim2.fromScale(0, 1)
	redeem.Size = UDim2.new(1, 0, 0, 44)
	redeem.Activated:Connect(function()
		if #box.Text > 0 then
			Net.fire("RedeemCode", string.sub(box.Text, 1, 40))
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	Modal.register(panel)
end

function CodesController.start()
	HudController.setCodesToggle(toggle)
end

return CodesController
