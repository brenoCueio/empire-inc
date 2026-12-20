--!strict
--[[
	HudController: interface mínima da Etapa 0, para testar o caminho completo
	servidor -> cliente -> servidor:
	- mostra o patrimônio pessoal e os diamantes vindos do servidor;
	- mostra o ambiente (DEV/TEST) para nunca confundir com produção;
	- botão de teste "+E$ 1.000", visível só quando o servidor permite.

	A interface final (ver GDD, seção Interface) entra na Etapa 8.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Types = require(ReplicatedStorage.Shared.Types)

local HudController = {}

local player = Players.LocalPlayer
local remotes: Folder
local cashLabel: TextLabel
local diamondLabel: TextLabel
local envLabel: TextLabel
local devButton: TextButton

local function makeLabel(parent: Instance, name: string, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.Size = UDim2.new(1, 0, 0, 28)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.fromRGB(255, 255, 255)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = ""
	label.Parent = parent
	return label
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EmpireHud"
	gui.ResetOnSpawn = false

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Position = UDim2.fromOffset(12, 12)
	panel.Size = UDim2.new(0.3, 0, 0, 150)
	panel.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
	panel.BackgroundTransparency = 0.2
	panel.Parent = gui

	-- Largura relativa à tela, com limites para celular pequeno e monitor grande.
	local sizeLimit = Instance.new("UISizeConstraint")
	sizeLimit.MinSize = Vector2.new(220, 150)
	sizeLimit.MaxSize = Vector2.new(360, 150)
	sizeLimit.Parent = panel

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = panel

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.PaddingTop = UDim.new(0, 8)
	padding.PaddingBottom = UDim.new(0, 8)
	padding.Parent = panel

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = panel

	cashLabel = makeLabel(panel, "Cash", 1)
	diamondLabel = makeLabel(panel, "Diamonds", 2)
	envLabel = makeLabel(panel, "Environment", 3)
	envLabel.TextColor3 = Color3.fromRGB(255, 196, 61)

	devButton = Instance.new("TextButton")
	devButton.Name = "DevAddCash"
	devButton.LayoutOrder = 4
	devButton.Size = UDim2.new(1, 0, 0, 44) -- 44 px: altura mínima confortável para toque
	devButton.BackgroundColor3 = Color3.fromRGB(46, 160, 67)
	devButton.Font = Enum.Font.GothamBold
	devButton.TextScaled = true
	devButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	devButton.Visible = false
	devButton.Parent = panel
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 8)
	buttonCorner.Parent = devButton

	devButton.Activated:Connect(function()
		(remotes:WaitForChild("DevCommand") :: RemoteEvent):FireServer("addCash", 1000)
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

local function render(state: Types.ClientState)
	local locale = state.locale
	cashLabel.Text =
		`{Strings.get("hud.personalCash", locale)}: {Format.money(state.personalCash, locale)}`
	diamondLabel.Text =
		`{Strings.get("hud.diamonds", locale)}: {Format.integer(state.diamonds, locale)}`
	envLabel.Text =
		Strings.get("hud.environment", locale, { env = string.upper(state.environment) })
	envLabel.Visible = state.environment ~= "prod"
	devButton.Text = Strings.get("dev.addCash", locale)
	devButton.Visible = state.devTools
end

function HudController.init()
	remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	build()
end

function HudController.start()
	local stateSync = remotes:WaitForChild("StateSync") :: RemoteEvent
	stateSync.OnClientEvent:Connect(render)
	local requestState = remotes:WaitForChild("RequestState") :: RemoteEvent
	requestState:FireServer()
end

return HudController
