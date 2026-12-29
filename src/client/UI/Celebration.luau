--!strict
--[[
	Celebration: comemoração de prêmio ou compra. A caixa balança, abre em
	brilho e mostra cada item recebido; com dinheiro, notas voam até o saldo.
	Toque abre na hora ou fecha.
]]

local TweenService = game:GetService("TweenService")

local Controllers = script.Parent.Parent.Controllers
local Quality = require(script.Parent.Parent.Quality)
local HudController = require(Controllers.HudController)
local SoundController = require(Controllers.SoundController)
local Theme = require(script.Parent.Theme)

local GOLD_DARK = Color3.fromRGB(92, 74, 30)

local Celebration = {}

export type Options = {
	title: string,
	cards: { { big: boolean, text: string, draw: (Instance) -> () } },
	hint: string,
	cash: boolean?,
	box: string?,
}

local overlay: Frame? = nil

function Celebration.dismiss()
	if overlay then
		overlay:Destroy()
		overlay = nil
	end
end

-- Notas voando até o saldo.
local function flyMoney(layer: Frame)
	local goal = HudController.cashPosition()
	for n = 1, 12 do
		local note = Theme.label(layer, "Note", 28, Theme.fonts.bold)
		note.AnchorPoint = Vector2.new(0.5, 0.5)
		note.Size = UDim2.fromOffset(36, 36)
		note.TextXAlignment = Enum.TextXAlignment.Center
		note.Text = "💵"
		note.ZIndex = 5
		note.Rotation = n * 40
		local angle = n / 12 * math.pi * 2
		note.Position = UDim2.fromScale(0.5, 0.45)
		TweenService:Create(note, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
			Position = UDim2.new(0.5, math.cos(angle) * 110, 0.45, math.sin(angle) * 80),
		}):Play()
		task.delay(0.35 + n * 0.04, function()
			if note.Parent then
				TweenService:Create(
					note,
					TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Position = goal, TextTransparency = 0.3, Rotation = 0 }
				):Play()
				task.delay(0.5, function()
					note:Destroy()
				end)
			end
		end)
	end
end

local function sparkle(layer: Frame)
	for n = 1, 18 do
		local dot = Instance.new("Frame")
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BorderSizePixel = 0
		dot.BackgroundColor3 = if n % 2 == 0 then Theme.colors.gold else Theme.colors.text
		dot.Size = UDim2.fromOffset(10, 10)
		dot.Rotation = 45
		dot.Position = UDim2.fromScale(0.5, 0.42)
		dot.ZIndex = 4
		dot.Parent = layer
		local angle = n / 18 * math.pi * 2
		local reach = if n % 3 == 0 then 240 else 170
		TweenService
			:Create(dot, TweenInfo.new(0.8, Enum.EasingStyle.Quad), {
				Position = UDim2.new(
					0.5,
					math.cos(angle) * reach,
					0.42,
					math.sin(angle) * reach * 0.7
				),
				Size = UDim2.fromOffset(2, 2),
				BackgroundTransparency = 1,
			})
			:Play()
		task.delay(0.85, function()
			dot:Destroy()
		end)
	end
end

-- Caixa balança, abre em brilho e mostra cada prêmio. Toque fecha.
function Celebration.show(gui: ScreenGui, options: Options)
	Celebration.dismiss()
	local layer = Instance.new("Frame")
	layer.Name = "Celebrate"
	layer.Size = UDim2.fromScale(1, 1)
	layer.BackgroundColor3 = Color3.new(0, 0, 0)
	layer.BackgroundTransparency = 0.35
	layer.Active = true
	layer.ZIndex = 20
	layer.Parent = gui
	overlay = layer
	local tap = Instance.new("TextButton")
	tap.Name = "Tap"
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.Size = UDim2.fromScale(1, 1)
	tap.ZIndex = 6
	tap.Parent = layer

	local box = Theme.label(layer, "Box", 110, Theme.fonts.bold)
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.45)
	box.Size = UDim2.fromOffset(160, 160)
	box.TextXAlignment = Enum.TextXAlignment.Center
	box.Text = options.box or "🎁"
	box.Rotation = -8
	local shake = TweenService:Create(
		box,
		TweenInfo.new(0.09, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 5, true),
		{ Rotation = 8 }
	)
	shake:Play()
	local opened = false
	local function open()
		if opened or overlay ~= layer then
			return
		end
		opened = true
		box:Destroy()
		SoundController.play("levelUp")
		if Quality.value("effects") > 0 then
			sparkle(layer)
		end
		local title = Theme.label(layer, "Title", 26, Theme.fonts.title, Theme.colors.gold)
		title.AnchorPoint = Vector2.new(0.5, 0)
		title.Position = UDim2.fromScale(0.5, 0.1)
		title.Size = UDim2.new(0.9, 0, 0, 34)
		title.TextXAlignment = Enum.TextXAlignment.Center
		title.Text = options.title
		local count = #options.cards
		for i, info in options.cards do
			local card = Instance.new("Frame")
			card.AnchorPoint = Vector2.new(0.5, 0.5)
			card.Position = UDim2.new(0.5, (i - (count + 1) / 2) * 250, 0.48, 0)
			card.Size = UDim2.fromOffset(230, 250)
			card.BackgroundColor3 = if info.big then GOLD_DARK else Theme.colors.panel
			card.ZIndex = 3
			Theme.corner(card, 16)
			Theme.stroke(card, Theme.colors.gold, 2)
			local grow = Instance.new("UIScale")
			grow.Scale = 0.3
			grow.Parent = card
			card.Parent = layer
			local art = Instance.new("Frame")
			art.BackgroundTransparency = 1
			art.Position = UDim2.fromOffset(12, 12)
			art.Size = UDim2.new(1, -24, 1, -84)
			art.Parent = card
			info.draw(art)
			local text = Theme.label(card, "Text", 19, Theme.fonts.title)
			text.AnchorPoint = Vector2.new(0, 1)
			text.Position = UDim2.new(0, 10, 1, -10)
			text.Size = UDim2.new(1, -20, 0, 56)
			text.TextXAlignment = Enum.TextXAlignment.Center
			text.Text = info.text
			TweenService:Create(
				grow,
				TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end
		local hint = Theme.label(layer, "Hint", 15, Theme.fonts.body, Theme.colors.textMuted)
		hint.AnchorPoint = Vector2.new(0.5, 1)
		hint.Position = UDim2.fromScale(0.5, 0.94)
		hint.Size = UDim2.new(0.9, 0, 0, 40)
		hint.TextXAlignment = Enum.TextXAlignment.Center
		hint.Text = options.hint
		if options.cash then
			SoundController.play("money")
			flyMoney(layer)
		end
	end
	tap.Activated:Connect(function()
		if opened then
			Celebration.dismiss()
		else
			open()
		end
	end)
	task.delay(0.65, open)
	task.delay(8, function()
		if overlay == layer then
			Celebration.dismiss()
		end
	end)
end

return Celebration
