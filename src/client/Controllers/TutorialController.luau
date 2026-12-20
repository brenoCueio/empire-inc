--!strict
--[[
	TutorialController: mostra o passo atual do tutorial (cartão no topo) e,
	no passo "claimLot", uma seta dourada (Beam) do jogador até o terreno
	livre mais próximo. Passos com "OK" avisam o servidor, que decide.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Parent.UI.Theme)
local PlotController = require(script.Parent.PlotController)

local TutorialController = {}

local player = Players.LocalPlayer
local remotes: Folder
local card: Frame
local titleLabel: TextLabel
local bodyLabel: TextLabel
local okButton: TextButton
local currentStep = ""

-- Seta: Beam entre um anexo no jogador e outro no terreno alvo.
local beam: Beam
local fromAttachment: Attachment
local toAttachment: Attachment
local anchorPart: Part

local function t(key: string): string
	return Strings.get(key, ClientState.locale())
end

local function buildCard(gui: ScreenGui)
	card = Instance.new("Frame")
	card.Name = "Tutorial"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 12)
	card.Size = UDim2.fromScale(0.6, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Theme.colors.background
	card.BackgroundTransparency = 0.05
	card.Visible = false
	Theme.corner(card, 14)
	Theme.stroke(card)
	Theme.padding(card, 12)
	card.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(260, 0)
	limit.MaxSize = Vector2.new(460, math.huge)
	limit.Parent = card
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = card

	titleLabel = Theme.label(card, "Title", 18, Theme.fonts.title, Theme.colors.gold)
	titleLabel.LayoutOrder = 1
	titleLabel.Size = UDim2.new(1, 0, 0, 22)
	bodyLabel = Theme.label(card, "Body", 15, Theme.fonts.body)
	bodyLabel.LayoutOrder = 2
	bodyLabel.Size = UDim2.fromScale(1, 0)
	bodyLabel.AutomaticSize = Enum.AutomaticSize.Y
	okButton = Theme.button(card, "Ok")
	okButton.LayoutOrder = 3
	okButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	okButton.Activated:Connect(function()
		if Tutorial.ACK_STEPS[currentStep] then
			(remotes:WaitForChild("TutorialAck") :: RemoteEvent):FireServer(currentStep)
			card.Visible = false
		end
	end)
end

local function buildBeam()
	anchorPart = Instance.new("Part")
	anchorPart.Name = "TutorialTarget"
	anchorPart.Anchored = true
	anchorPart.CanCollide = false
	anchorPart.CanQuery = false
	anchorPart.CanTouch = false
	anchorPart.Transparency = 1
	anchorPart.Size = Vector3.one
	anchorPart.Parent = Workspace

	toAttachment = Instance.new("Attachment")
	toAttachment.Parent = anchorPart
	fromAttachment = Instance.new("Attachment")

	beam = Instance.new("Beam")
	beam.Attachment0 = fromAttachment
	beam.Attachment1 = toAttachment
	beam.Color = ColorSequence.new(Theme.colors.gold)
	beam.Width0 = 1.2
	beam.Width1 = 1.2
	beam.FaceCamera = true
	beam.LightEmission = 0.6
	beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	beam.TextureSpeed = 1.5
	beam.TextureLength = 3
	beam.Enabled = false
	beam.Parent = anchorPart
end

local function attachToCharacter(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root then
		fromAttachment.Parent = root
	end
end

local function render(state: Types.ClientState)
	currentStep = state.tutorialStep
	local visible = currentStep ~= "done"
	card.Visible = visible
	if visible then
		titleLabel.Text = t(`tutorial.{currentStep}.title`)
		bodyLabel.Text = t(`tutorial.{currentStep}.body`)
		okButton.Visible = Tutorial.ACK_STEPS[currentStep] == true
		okButton.Text = t("common.ok")
	end
	beam.Enabled = currentStep == "claimLot"
end

function TutorialController.init()
	remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	local gui = Instance.new("ScreenGui")
	gui.Name = "EmpireTutorial"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	buildCard(gui)
	buildBeam()
end

function TutorialController.start()
	if player.Character then
		task.spawn(attachToCharacter, player.Character)
	end
	player.CharacterAdded:Connect(attachToCharacter)
	ClientState.subscribe(render)

	-- Atualiza o alvo da seta poucas vezes por segundo (barato para celular).
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		if not beam.Enabled then
			return
		end
		elapsed += dt
		if elapsed < 0.5 then
			return
		end
		elapsed = 0
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local lot = PlotController.nearestFreeLot(root.Position)
		local board = lot and lot:FindFirstChild("SignBoard") :: BasePart?
		if board then
			anchorPart.CFrame = CFrame.new(board.Position)
		else
			beam.Enabled = false
		end
	end)
end

return TutorialController
