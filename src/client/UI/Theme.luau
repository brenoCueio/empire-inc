--!strict
--[[
	Theme: identidade visual da interface do Empire Tycoon Inc.
	Azul-noite com dourado. Toda tela usa estas cores e fontes, nunca valores soltos.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ClickReach = require(ReplicatedStorage.Shared.Logic.ClickReach)
local ClientState = require(script.Parent.Parent.ClientState)
local LostKeys = require(ReplicatedStorage.Shared.Logic.LostKeys)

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
-- Activated. Se o clique chega ao jogo e não ao botão, vale o lugar dele
-- (ClickReach). Os três caminhos contam uma vez só.
local pressable: { [any]: () -> () } = {}
-- Um clique do mouse, uma ação: se ela troca a tela ou a lista, o botão novo
-- que ficou embaixo do mouse não pode valer pelo mesmo clique.
local CLICK = 0.05
local lastClick = -1
local function clickOnce(press: () -> ())
	if os.clock() - lastClick < CLICK then
		return
	end
	press()
	lastClick = os.clock()
end
-- Para o log de cliques de DEV e TESTE: onde estão os botões de fechar da tela
-- `screen`.
local function pressRects(screen: Instance?): string
	local out = {}
	for button in pressable do
		if screen and button:IsDescendantOf(screen) and button.AbsoluteSize.X > 0 then
			local p, s = button.AbsolutePosition, button.AbsoluteSize
			table.insert(out, string.format("%s %d,%d %dx%d", button.Name, p.X, p.Y, s.X, s.Y))
		end
	end
	return table.concat(out, "; ")
end

local watching = false
local function watchClicks()
	if watching then
		return
	end
	watching = true
	local function clicked(at: Vector2, processed: any)
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		if playerGui then
			local under = playerGui:GetGuiObjectsAtPosition(at.X, at.Y) :: any
			local button = ClickReach.find(under, pressable)
				or ClickReach.near(at.X, at.Y, under, pressable)
			-- Só DEV e TESTE: um clique perdido diz no log onde caiu e em quê.
			local state = ClientState.get()
			if state and state.devTools then
				print(
					"[Painel] clique",
					math.floor(at.X),
					math.floor(at.Y),
					"processed=",
					processed,
					UserInputService.MouseBehavior,
					under[1] and under[1]:GetFullName() or "nada",
					"fechar=",
					pressRects(under[1] and under[1]:FindFirstAncestorWhichIsA("LayerCollector"))
				)
			end
			if button then
				clickOnce(pressable[button])
			end
		end
	end
	local heard = 0
	local begun = false
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			heard += 1
			begun = true
			clicked(Vector2.new(input.Position.X, input.Position.Y), processed)
		end
	end)
	-- Clique engolido: o botão do mouse desceu e nenhum InputBegan chegou (faixa
	-- direita da tela, reteste em c4b61f1). O estado do mouse ainda conta: o
	-- botão registrado responde, e o log de DEV e TESTE mostra "engolido".
	-- Um clique mais curto que um quadro escapa dessa conferência: se só o soltar
	-- chegou, vale o lugar dele (suspeita do "Chamar veículo" em 322d5b1).
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			if not begun and not GuiService.MenuIsOpen then
				heard += 1
				clicked(Vector2.new(input.Position.X, input.Position.Y), "só soltou")
			end
			begun = false
		end
	end)
	local down, before = false, 0
	RunService.RenderStepped:Connect(function()
		local now = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		if now and not down then
			local at = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			local count = before
			task.delay(0.1, function()
				if heard == count and not GuiService.MenuIsOpen then
					begun = down -- ainda apertado: o soltar não conta de novo
					clicked(at, "engolido")
				end
			end)
		end
		down = now
		before = heard
	end)
end

-- `gap` é a espera entre dois cliques (menor em botões de repetir). O Activated
-- do mesmo clique do mouse chega ao soltar e não conta de novo, por mais que o
-- jogador demore.
function Theme.onPress(button: GuiButton, act: () -> (), gap: number?)
	local pressed = false
	local byMouse = false
	local function press()
		if pressed then
			return
		end
		pressed = true
		byMouse = true
		task.delay(gap or 0.6, function()
			pressed = false
		end)
		act()
	end
	watchClicks()
	pressable[button] = press
	button.Destroying:Once(function()
		pressable[button] = nil
	end)
	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			clickOnce(press)
		end
	end)
	button.Activated:Connect(function(input: InputObject?)
		local mouse = input and input.UserInputType == Enum.UserInputType.MouseButton1
		if mouse and byMouse then
			byMouse = false
			return
		end
		press()
		byMouse = false
	end)
end

-- Campo de texto: recebe o teclado ao apertar o mouse, não ao soltar. A tecla
-- que chega no mesmo quadro do clique passa antes disso: as letras do primeiro
-- segundo são conferidas e o começo perdido volta para o campo.
local RESCUE = { 0.35, 1, 2 }
-- Letras e números desde o último clique. Escuta única e permanente: uma
-- criada só depois do clique já não ouviria a tecla do mesmo quadro.
local pressed = ""
-- Apagou desde o clique: o texto menor é escolha de quem digita.
local edited = false
-- Digitando muito rápido, a tecla chega antes do próprio clique, às vezes em
-- outro quadro ("banca" virava "anca"): as deste intervalo também contam.
local EARLY = 0.15
local keys: { LostKeys.Key } = {}
-- Teclas do teclado desde o clique, com letra ou sem: só para o log.
local heardKeys = 0
local firstKey = ""
local listening = false
local function listen()
	if listening then
		return
	end
	listening = true
	UserInputService.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			pressed = LostKeys.recent(keys, os.clock(), EARLY)
			edited, heardKeys = false, 0
			table.clear(keys)
		elseif input.UserInputType == Enum.UserInputType.Keyboard and #pressed < 40 then
			heardKeys += 1
			if input.KeyCode == Enum.KeyCode.Backspace or input.KeyCode == Enum.KeyCode.Delete then
				edited = true
				return
			end
			if heardKeys == 1 then
				firstKey = input.KeyCode.Name
			end
			-- Na tela (c9cbdf1) esta consulta voltou vazia em todas as letras: sem
			-- ela, vale o código da própria tecla (letras e números são ASCII).
			local char = UserInputService:GetStringForKeyCode(input.KeyCode)
			if char == "" then
				char = LostKeys.fromCode(input.KeyCode.Value)
			end
			if string.match(char, "^%w$") then
				char = string.lower(char)
				pressed ..= char
				table.insert(keys, { char = char, at = os.clock() })
				if #keys > 8 then
					table.remove(keys, 1)
				end
			end
		end
	end)
end

function Theme.quickFocus(box: TextBox)
	listen()
	box.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 and not box:IsFocused() then
			box:CaptureFocus()
		end
	end)
	-- A conferência conta do foco, não do clique: com o jogo pesado o campo só
	-- recebe o teclado ao soltar o botão, e antes as letras até ali sumiam
	-- ("banca" virava "nca", teste na tela em adf62c0).
	local turn = 0
	box.Focused:Connect(function()
		turn += 1
		local mine = turn
		local before = box.Text
		for _, wait in RESCUE do
			task.delay(wait, function()
				-- Um quadro para a última tecla chegar também ao campo.
				RunService.Heartbeat:Wait()
				if mine ~= turn or edited or not box:IsFocused() then
					return
				end
				if string.sub(box.Text, 1, #before) ~= before then
					return
				end
				local typed = string.sub(box.Text, #before + 1)
				local missing = LostKeys.missing(pressed, typed)
				-- Só DEV e TESTE: se uma letra sumir, o log diz o que chegou ao jogo.
				local state = ClientState.get()
				if state and state.devTools and (typed ~= "" or heardKeys > 0) then
					print(
						`[Campo] {box.Name} aos {wait}s: teclas={heardKeys} primeira={firstKey} letras="{pressed}" campo="{typed}" devolve="{missing}"`
					)
				end
				if missing ~= "" then
					box.Text = before .. missing .. typed
					box.CursorPosition = #box.Text + 1
				end
			end)
		end
	end)
end

return Theme
