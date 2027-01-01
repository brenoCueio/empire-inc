--!strict
--[[
	Theme: identidade visual da interface do Empire Tycoon Inc.
	Azul-noite com dourado. Toda tela usa estas cores e fontes, nunca valores soltos.
]]

local Theme = {}

Theme.colors = table.freeze({
	background = Color3.fromRGB(18, 23, 38),
	panel = Color3.fromRGB(28, 35, 56),
	panelLight = Color3.fromRGB(40, 49, 76),
	gold = Color3.fromRGB(255, 196, 61),
	text = Color3.fromRGB(245, 246, 250),
	textMuted = Color3.fromRGB(165, 173, 194),
	positive = Color3.fromRGB(76, 201, 122),
	negative = Color3.fromRGB(240, 98, 98),
	action = Color3.fromRGB(46, 160, 92),
	actionDark = Color3.fromRGB(30, 118, 66),
})

Theme.fonts = table.freeze({
	title = Enum.Font.GothamBlack,
	bold = Enum.Font.GothamBold,
	body = Enum.Font.GothamMedium,
})

Theme.TOUCH_MIN = 44 -- altura mínima de botão para toque (px)

function Theme.corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = parent
end

function Theme.padding(parent: Instance, px: number)
	local p = Instance.new("UIPadding")
	p.PaddingLeft = UDim.new(0, px)
	p.PaddingRight = UDim.new(0, px)
	p.PaddingTop = UDim.new(0, px)
	p.PaddingBottom = UDim.new(0, px)
	p.Parent = parent
end

function Theme.stroke(parent: Instance, color: Color3?, thickness: number?)
	local s = Instance.new("UIStroke")
	s.Color = color or Theme.colors.gold
	s.Thickness = thickness or 1.5
	s.Transparency = 0.35
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

function Theme.label(
	parent: Instance,
	name: string,
	textSize: number,
	font: Enum.Font?,
	color: Color3?
): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Font = font or Theme.fonts.body
	l.TextSize = textSize
	l.TextColor3 = color or Theme.colors.text
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = ""
	l.Parent = parent
	return l
end

function Theme.button(parent: Instance, name: string, color: Color3?): TextButton
	local b = Instance.new("TextButton")
	b.Name = name
	b.AutoButtonColor = true
	b.BackgroundColor3 = color or Theme.colors.action
	b.Font = Theme.fonts.bold
	b.TextSize = 16
	b.TextColor3 = Theme.colors.text
	b.Text = ""
	b.Size = UDim2.fromOffset(120, Theme.TOUCH_MIN)
	Theme.corner(b, 10)
	-- Letra branca sobre o dourado não se lê: botão dourado escurece a letra.
	local function contrast()
		if b.BackgroundColor3 == Theme.colors.gold then
			b.TextColor3 = Theme.colors.background
		elseif b.TextColor3 == Theme.colors.background then
			b.TextColor3 = Theme.colors.text
		end
	end
	contrast()
	b:GetPropertyChangedSignal("BackgroundColor3"):Connect(contrast)
	b.Parent = parent
	return b
end

-- Botão de fechar ou sair: age assim que o mouse aperta. Activated espera
-- soltar em cima do mesmo botão, e se a tela muda nesse meio tempo o clique
-- se perde (o X das Finanças ignorava cliques). Toque e controle seguem no
-- Activated; o par aperta e solta conta uma vez só.
function Theme.onPress(button: GuiButton, act: () -> ())
	local pressed = false
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			pressed = true
			task.delay(0.6, function()
				pressed = false
			end)
			act()
		end
	end)
	button.Activated:Connect(function()
		if not pressed then
			act()
		end
	end)
end

-- Campo de texto: recebe o teclado ao apertar o mouse, não ao soltar, para
-- não perder as primeiras letras de quem digita logo depois de clicar.
function Theme.quickFocus(box: TextBox)
	box.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not box:IsFocused() then
			box:CaptureFocus()
		end
	end)
end

return Theme
