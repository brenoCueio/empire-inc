--!strict
--[[
	MachineController: máquinas que vendem sozinhas, no mundo e no painel.

	No mundo (todas as do servidor, pela tag Machines.TAG): mercadoria à vista
	conforme o estoque, luz de estado, luzes de nível, e o produto caindo, servido no
	copo ou rolando a cada venda. Nas do próprio jogador: E repõe com a caixa da
	mão ou abre o painel; clicar na máquina também abre.

	Painel: "Esta máquina" (estoque por produto, vendas, faturamento, custo,
	lucro bruto, repositor, melhorias, histórico) e "Todas" (por categoria, da
	mais lucrativa para a menos). Só envia intenções; o servidor confere.
]]

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Machines = require(ReplicatedStorage.Shared.Config.Machines)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local MachineLogic = require(ReplicatedStorage.Shared.Logic.MachineLogic)
local PromptText = require(ReplicatedStorage.Shared.Logic.PromptText)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local Panel = require(script.Parent.Parent.UI.Panel)
local Theme = require(script.Parent.Parent.UI.Theme)
local Tile = require(script.Parent.Parent.UI.Tile)
local BuildController = require(script.Parent.BuildController)
local HudController = require(script.Parent.HudController)
local SoundController = require(script.Parent.SoundController)
local StoreController = require(script.Parent.StoreController)

local MachineController = {}

local player = Players.LocalPlayer
local VIEW = 90 -- studs da câmera para animar uma venda
local LIGHT = table.freeze({
	on = Color3.fromRGB(70, 200, 120),
	empty = Color3.fromRGB(255, 70, 60),
	blocked = Color3.fromRGB(255, 196, 61),
	off = Color3.fromRGB(40, 42, 48),
}) :: { [string]: Color3 }

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function productName(id: string): string
	local p = Products.get(id)
	return if p then `{p.icon} {t(`product.{id}`)}` else t("store.empty")
end

local function carrying(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("Carrying") == true
end

-- ----------------------------------------------------------------- mundo

local function number(model: Model, name: string): number
	local v = model:GetAttribute(name)
	return if type(v) == "number" then v else 0
end

-- Mercadoria, luz de estado e luzes de nível.
local function paint(model: Model)
	local fill = model:GetAttribute("VendFill")
	local share: { number } = {}
	if type(fill) == "string" then
		for u, cap in string.gmatch(fill, "(%d+)/(%d+)") do
			table.insert(share, (tonumber(u) or 0) / math.max(1, tonumber(cap) or 1))
		end
	end
	local count: { [number]: number } = {}
	local goods: { { part: BasePart, k: number, n: number } } = {}
	local level = number(model, "VendLevel")
	local state = model:GetAttribute("VendState")
	local machine = Machines.LIST[model:GetAttribute("ItemId") :: any]
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			local k, n = string.match(d.Name, "^Goods_(%d+)_(%d+)$")
			local lit = string.match(d.Name, "^Level_(%d+)$")
			if k and n then
				local slot, index = tonumber(k) :: number, tonumber(n) :: number
				count[slot] = math.max(count[slot] or 0, index)
				table.insert(goods, { part = d, k = slot, n = index })
			elseif lit then
				local on = level >= (tonumber(lit) :: number)
				d.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
				d.Color = if on then Theme.colors.gold else LIGHT.off
			elseif machine and machine.play then
				continue -- modelo de decoração: as luzes são dele
			elseif d.Name == "Screen" then
				d.Color = LIGHT[if type(state) == "string" then state else "off"] or LIGHT.off
			elseif d.Name == "Sign" then
				d.Material = if state == "off"
					then Enum.Material.SmoothPlastic
					else Enum.Material.Neon
			end
		end
	end
	for _, g in goods do
		-- Com uma unidade que seja, aparece uma peça.
		local shown = math.ceil(count[g.k] * (share[g.k] or 0))
		g.part.Transparency = if g.n <= shown then 0 else 1
	end
end

local function effectPart(at: CFrame, size: Vector3, color: Color3, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Name = "VendEffect"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Shape = shape or Enum.PartType.Block
	p.Size = size
	p.Color = color
	p.CFrame = at
	p.Parent = Workspace
	return p
end

local function slide(part: BasePart, goal: CFrame, seconds: number, style: Enum.EasingStyle)
	local out = if style == Enum.EasingStyle.Quad
		then Enum.EasingDirection.In
		else Enum.EasingDirection.Out
	TweenService:Create(part, TweenInfo.new(seconds, style, out), { CFrame = goal }):Play()
end

-- Partes do brinquedo que ficam no chão enquanto o resto balança.
local STILL = { Base = true, CoinBox = true, Coil = true, Wheel = true, Chassis = true }

-- Bola da frente da cesta até o aro, em arco.
local function hoop(model: Model)
	local root, rim = model.PrimaryPart, model:FindFirstChild("Board")
	if not root or not rim or not rim:IsA("BasePart") then
		return
	end
	local goal = rim.Position - root.CFrame.LookVector * 0.85 - Vector3.new(0, 1, 0)
	local from = root.Position - root.CFrame.LookVector * 5
	from = Vector3.new(from.X, model:GetPivot().Position.Y + 4, from.Z)
	local ball =
		effectPart(CFrame.new(from), Vector3.one, Color3.fromRGB(226, 120, 50), Enum.PartType.Ball)
	task.spawn(function()
		local start = os.clock()
		while os.clock() - start < 1.1 do
			local k = (os.clock() - start) / 1.1
			ball.CFrame =
				CFrame.new(from:Lerp(goal, k) + Vector3.new(0, math.sin(k * math.pi) * 4, 0))
			task.wait()
		end
		SoundController.play("vendDrop", goal)
		slide(ball, CFrame.new(goal - Vector3.new(0, 5, 0)), 0.5, Enum.EasingStyle.Quad)
		task.wait(0.5)
		ball:Destroy()
	end)
end

-- Uso pago em andamento, pelo tempo da ficha. Só desenho, neste aparelho.
local playing: { [Model]: number } = {} -- até quando (os.clock)
local function play(model: Model, anim: string, sound: string)
	local camera = Workspace.CurrentCamera
	local root = model.PrimaryPart
	if not camera or not root then
		return
	end
	if (root.Position - camera.CFrame.Position).Magnitude > VIEW then
		return
	end
	SoundController.play(sound, root.Position)
	local seconds = math.max(1, number(model, "VendDur"))
	local already = playing[model] ~= nil
	playing[model] = os.clock() + seconds
	if already or anim == "still" then
		return -- segunda pessoa na mesma peça: a animação só dura mais
	end
	local lit: { { part: BasePart, color: Color3 } } = {}
	local moving: { { part: BasePart, rest: CFrame } } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			if d.Material == Enum.Material.Neon then
				table.insert(lit, { part = d, color = d.Color })
			end
			if anim == "rock" and d.Anchored and d ~= root and not STILL[d.Name] then
				table.insert(moving, { part = d, rest = d.CFrame })
			end
		end
	end
	local pivot = root.CFrame
	task.spawn(function()
		local start, step = os.clock(), 0
		while model.Parent and os.clock() < playing[model] do
			local time = os.clock() - start
			step += 1
			if anim == "rock" then
				-- Começa e termina parado.
				local left = playing[model] - os.clock()
				local ease = math.min(1, time, math.max(0, left))
				local turn = pivot
					* CFrame.Angles(
						math.sin(time * 4) * 0.07 * ease,
						0,
						math.cos(time * 3) * 0.04 * ease
					)
					* pivot:Inverse()
				for _, m in moving do
					m.part.CFrame = turn * m.rest
				end
				task.wait()
			elseif anim == "hoops" then
				hoop(model)
				task.wait(2.5)
			elseif anim == "flash" then
				task.wait(3)
				for _, l in lit do
					l.part.Color = Color3.new(1, 1, 1)
				end
				task.wait(0.15)
				for _, l in lit do
					l.part.Color = l.color
				end
			else
				for i, l in lit do
					l.part.Color =
						l.color:Lerp(Color3.new(1, 1, 1), if (i + step) % 2 == 0 then 0.5 else 0)
				end
				task.wait(0.35)
			end
		end
		for _, l in lit do
			l.part.Color = l.color
		end
		for _, m in moving do
			m.part.CFrame = m.rest
		end
		playing[model] = nil
	end)
end

-- Venda em andamento: a espera dura o que a máquina leva de verdade e o
-- produto aparece na saída no fim dela.
local function serve(model: Model)
	local spec = Machines.LIST[model:GetAttribute("ItemId") :: any]
	if spec and spec.play then
		play(model, spec.anim, spec.sound)
		return
	end
	local camera = Workspace.CurrentCamera
	local outlet = model:FindFirstChild("Outlet", true)
	if not spec or not camera or not outlet or not outlet:IsA("BasePart") then
		return
	end
	if (outlet.Position - camera.CFrame.Position).Magnitude > VIEW then
		return
	end
	local wait = math.max(0.6, number(model, "VendDur"))
	-- +Z é a frente da peça; a peça da saída não é girada.
	local face = outlet.CFrame * CFrame.new(0, 0, outlet.Size.Z / 2 + 0.15)
	if spec.anim == "pour" then
		SoundController.play(spec.sound, outlet.Position)
		local cup = effectPart(
			face * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(0.5, 0.36, 0.36),
			Color3.fromRGB(245, 245, 245),
			Enum.PartType.Cylinder
		)
		local coffee = spec.kind == "coffee"
		local stream = effectPart(
			face * CFrame.new(0, 0.95, 0),
			if coffee then Vector3.new(0.08, 0.8, 0.08) else Vector3.new(0.24, 0.24, 0.24),
			if coffee then Color3.fromRGB(70, 42, 26) else Color3.fromRGB(250, 236, 190),
			if coffee then nil else Enum.PartType.Ball
		)
		task.delay(wait, function()
			stream:Destroy()
		end)
		task.delay(wait + Machines.TAKE_SECONDS, function()
			cup:Destroy()
		end)
		return
	end
	-- Cópia da mercadoria da frente: avança, cai e para na saída.
	local slot = number(model, "VendSlot")
	local source: BasePart? = nil
	local last = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local k, n = string.match(d.Name, "^Goods_(%d+)_(%d+)$")
			if k and tonumber(k) == slot and (tonumber(n) :: number) > last then
				source, last = d, tonumber(n) :: number
			end
		end
	end
	local from = source
	if not from then
		return
	end
	local start = from.CFrame
	local fall = math.min(0.5, wait * 0.4)
	task.delay(math.max(0, wait - fall - 0.5), function()
		if not outlet.Parent then
			return
		end
		local p = from:Clone()
		p:ClearAllChildren()
		p.Name = "VendEffect"
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.Parent = Workspace
		-- Para a frente, no eixo da máquina.
		local out = outlet.CFrame.LookVector * -0.5
		slide(p, start + out, 0.45, Enum.EasingStyle.Linear)
		task.wait(0.5)
		slide(
			p,
			outlet.CFrame * CFrame.new(0, 0, 0.1) * start.Rotation,
			fall,
			if spec.anim == "roll" then Enum.EasingStyle.Bounce else Enum.EasingStyle.Quad
		)
		task.wait(fall)
		SoundController.play(spec.sound, outlet.Position)
		task.wait(Machines.TAKE_SECONDS)
		p:Destroy()
	end)
end

local function use(model: Model, pid: string)
	if Mode.get() ~= "play" then
		return
	end
	local spec = Machines.LIST[model:GetAttribute("ItemId") :: any]
	if carrying() and not (spec and spec.play) then
		Net.fire("FillShelf", pid)
	else
		MachineController.open(pid)
	end
end

-- Aviso (E) e clique, só nas máquinas do próprio jogador.
local function control(model: Model)
	local pid = model:GetAttribute("Pid")
	local items = Territory.items()
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if type(pid) ~= "string" or not items or model.Parent ~= items or not anchor then
		return
	end
	local prompt = anchor:FindFirstChild("Vend") :: ProximityPrompt?
	if not prompt then
		local made = Instance.new("ProximityPrompt")
		made.Name = "Vend"
		made.KeyboardKeyCode = Enum.KeyCode.E
		made.MaxActivationDistance = 9
		made.RequiresLineOfSight = false
		made.Parent = anchor
		made.Triggered:Connect(function()
			use(model, pid)
		end)
		prompt = made
	end
	local spec = Machines.LIST[model:GetAttribute("ItemId") :: any]
	local action = if carrying() and not (spec and spec.play)
		then "machine.restock"
		else "machine.manage"
	local p = prompt :: ProximityPrompt
	if p:GetAttribute("ActionKey") ~= action then
		PromptText.set(
			p,
			action,
			"machine.object",
			{ name = `@item.{model:GetAttribute("ItemId")}` }
		)
		PromptText.apply(p, ClientState.locale())
	end
	if not model:FindFirstChild("VendClick") then
		local click = Instance.new("ClickDetector")
		click.Name = "VendClick"
		click.MaxActivationDistance = 30
		click.Parent = model
		click.MouseClick:Connect(function()
			use(model, pid)
		end)
	end
end

local known: { [Model]: { RBXScriptConnection } } = {}

local function add(inst: Instance)
	if not inst:IsA("Model") or known[inst] then
		return
	end
	local model = inst
	local queued = false
	local function repaint()
		if queued then
			return
		end
		queued = true
		task.defer(function()
			queued = false
			if model.Parent then
				paint(model)
				control(model)
			end
		end)
	end
	local list = {
		model:GetAttributeChangedSignal("VendAt"):Connect(function()
			serve(model)
		end),
		model.DescendantAdded:Connect(function(d)
			-- Peça que chegou depois (streaming).
			if d:IsA("BasePart") then
				repaint()
			end
		end),
	}
	for _, name in { "VendFill", "VendState", "VendLevel" } do
		table.insert(list, model:GetAttributeChangedSignal(name):Connect(repaint))
	end
	known[model] = list
	repaint()
end

local function remove(inst: Instance)
	local list = known[inst :: Model]
	if list then
		for _, c in list do
			c:Disconnect()
		end
		known[inst :: Model] = nil
	end
end

-- ----------------------------------------------------------------- painel

local panel: Panel.Panel
local selected: string? = nil
local picking: number? = nil -- espaço escolhendo produto

local one: ScrollingFrame
local all: ScrollingFrame

local function scroller(page: Frame, name: string): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Size = UDim2.fromScale(1, 1)
	s.ScrollBarThickness = 5
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.Parent = page
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = s
	return s
end

local function clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local order = 0
local function row(parent: Instance, height: number, color: Color3?): Frame
	order += 1
	local f = Instance.new("Frame")
	f.Name = `Row{order}`
	f.LayoutOrder = order
	f.Size = UDim2.new(1, -8, 0, height)
	f.BackgroundColor3 = color or Theme.colors.panel
	f.BackgroundTransparency = if color then 0 else 1
	if color then
		Theme.corner(f, 10)
	end
	f.Parent = parent
	return f
end

local function text(
	parent: Instance,
	value: string,
	size: number,
	x: number,
	width: UDim,
	color: Color3?,
	bold: boolean?
): TextLabel
	local l = Theme.label(
		parent,
		"Text",
		size,
		if bold then Theme.fonts.bold else Theme.fonts.body,
		color
	)
	l.Position = UDim2.fromOffset(x, 0)
	l.Size = UDim2.new(width, UDim.new(1, 0))
	l.TextWrapped = false
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Text = value
	return l
end

local function heading(parent: Instance, value: string)
	text(row(parent, 24), value, 16, 0, UDim.new(1, 0), Theme.colors.gold, true)
end

local function machines(): { any }
	local state = ClientState.get()
	return (state and (state :: any).machines) or {}
end

local function nameOf(m: any): string
	return t("machine.name", { name = t(`item.{m.item}`), n = m.num })
end

local function stockOf(m: any): (number, number)
	local units = 0
	for _, slot in m.slots do
		units += slot.u
	end
	return units, m.cap * #m.slots
end

local function profit(x: any): number
	return x.r - x.c
end

local function statusColor(status: string): Color3
	return if status == "on"
		then Theme.colors.positive
		elseif status == "off" then Theme.colors.textMuted
		else Theme.colors.negative
end

local function seconds(value: number): string
	return Format.decimal(value, ClientState.locale())
end

-- Escolha do produto de um espaço: primeiro o que já está no depósito.
local function renderPicker(m: any, k: number)
	local head = row(one, Theme.TOUCH_MIN)
	text(head, t("machine.pick", { n = k }), 18, 0, UDim.new(1, -130), Theme.colors.gold, true)
	local back = Theme.button(head, "Back", Theme.colors.panelLight)
	back.AnchorPoint = Vector2.new(1, 0)
	back.Position = UDim2.fromScale(1, 0)
	back.Text = t("machine.back")
	back.Activated:Connect(function()
		picking = nil
		MachineController.render()
	end)
	local function option(label: string, id: string?)
		local b = Theme.button(row(one, 40), "Option", Theme.colors.panelLight)
		b.Size = UDim2.fromScale(1, 1)
		b.TextSize = 15
		b.Text = label
		if m.slots[k].f == id then
			b.BackgroundColor3 = Theme.colors.gold
		end
		b.Activated:Connect(function()
			Net.fire("MachineAction", m.pid, "product", k, id)
			picking = nil
			MachineController.render()
		end)
	end
	option(t("machine.any"), nil)
	local state = ClientState.get()
	local shop = state and (state :: any).shop
	local have, other = {}, {}
	for _, p in Products.LIST :: { any } do
		if Machines.accepts(m.item, p) then
			local stocked = shop
				and (
					(shop.stock[p.id] or 0) > 0
					or (shop.partial and (shop.partial[p.id] or 0) > 0)
				)
			table.insert(if stocked then have else other, p.id)
		end
	end
	for _, group in { { "machine.inDepot", have }, { "machine.toBuy", other } } :: { any } do
		if #group[2] > 0 then
			heading(one, t(group[1]))
			for _, id in group[2] do
				option(productName(id), id)
			end
		end
	end
end

local function restockerName(n: number): string
	local state = ClientState.get()
	local store = state and (state :: any).store
	local crew = store and store.crew and store.crew.restocker
	return if crew and crew[n] then crew[n].n else tostring(n)
end

local function renderOne()
	clear(one)
	order = 0
	local m: any = nil
	for _, other in machines() do
		if other.pid == selected then
			m = other
		end
	end
	if not m then
		local r = row(one, 60)
		local l = text(
			r,
			t(if #machines() == 0 then "machine.none" else "machine.pickOne"),
			16,
			0,
			UDim.new(1, 0),
			Theme.colors.textMuted
		)
		l.TextWrapped = true
		return
	end
	if picking and m.slots[picking] then
		renderPicker(m, picking)
		return
	end

	-- Estado e ações.
	local head = row(one, 46)
	local title = text(head, nameOf(m), 20, 0, UDim.new(0.68, 0), nil, true)
	title.Size = UDim2.new(0.68, 0, 0, 26)
	local info = text(
		head,
		t(if m.price then "machine.infoPlay" else "machine.info", {
			level = m.level,
			seconds = seconds(m.seconds),
			rate = seconds(m.rate),
		}),
		13,
		0,
		UDim.new(0.7, 0),
		Theme.colors.textMuted
	)
	info.Position = UDim2.fromOffset(0, 26)
	info.Size = UDim2.new(0.7, 0, 0, 20)
	local status = text(
		head,
		t(`machine.status.{m.status}`),
		16,
		0,
		UDim.new(0.3, 0),
		statusColor(m.status),
		true
	)
	status.Position = UDim2.fromScale(0.7, 0)
	status.TextXAlignment = Enum.TextXAlignment.Right

	local units, cap = stockOf(m)
	local tiles = Tile.row(row(one, Tile.HEIGHT), 5, 0)
	if m.price then
		tiles[1].set(t("machine.token"), money(m.price), t("machine.noStock"))
		tiles[2].set(t("machine.usesToday"), t("machine.uses", { n = m.today.n }))
	else
		tiles[1].set(
			t("machine.stock"),
			t("machine.units", { n = units }),
			t("machine.ofCap", { n = cap }),
			if units == 0 then Theme.colors.negative else nil
		)
		tiles[2].set(t("machine.soldToday"), t("machine.units", { n = m.today.n }))
	end
	tiles[3].set(t("machine.revenueToday"), money(m.today.r))
	tiles[4].set(t("machine.costToday"), money(m.today.c))
	tiles[5].set(
		t("machine.profitToday"),
		money(profit(m.today)),
		nil,
		if profit(m.today) > 0 then Theme.colors.positive else nil
	)

	local actions = row(one, Theme.TOUCH_MIN)
	local function action(index: number, name: string, label: string, color: Color3, act: () -> ())
		local b = Theme.button(actions, name, color)
		local total = if m.price then 2 else 4
		b.Position = UDim2.new((index - 1) / total, if index > 1 then 3 else 0, 0, 0)
		b.Size = UDim2.new(1 / total, if index > 1 and index < total then -6 else -3, 1, 0)
		b.TextSize = 14
		b.TextWrapped = true
		b.Text = label
		b.Activated:Connect(act)
	end
	local pid = m.pid
	if not m.price then
		action(
			1,
			"Ask",
			t(if m.ask then "machine.asking" else "machine.ask"),
			if m.ask then Theme.colors.panelLight else Theme.colors.action,
			function()
				Net.fire("MachineAction", pid, "restock")
			end
		)
	end
	action(
		if m.price then 1 else 2,
		"Toggle",
		t(if m.status == "off" then "machine.turnOn" else "machine.turnOff"),
		if m.status == "off" then Theme.colors.action else Theme.colors.panelLight,
		function()
			Net.fire("MachineAction", pid, "toggle")
		end
	)
	if not m.price then
		local staff = ClientState.get() and (ClientState.get() :: any).store
		local count = staff and staff.staff and staff.staff.restocker or 0
		action(
			3,
			"Staff",
			if m.by
				then t("machine.staffOne", { name = restockerName(m.by) })
				else t("machine.staffAny"),
			Theme.colors.panelLight,
			function()
				-- Cada toque passa para o próximo da equipe e volta a "qualquer um".
				local next = (m.by or 0) + 1
				Net.fire("MachineAction", pid, "staff", if next > count then 0 else next)
			end
		)
	end
	action(
		if m.price then 2 else 4,
		"Locate",
		t("machine.locate"),
		Theme.colors.panelLight,
		function()
			panel.close()
			BuildController.focusOn(pid)
		end
	)

	local nextLevel = Machines.LEVELS[m.level + 1]
	local up = row(one, 50, Theme.colors.panel)
	if nextLevel and m.upgrade then
		local spec = Machines.LIST[m.item]
		local hint = text(
			up,
			if m.price
				then t("machine.upgradePlay", {
					seconds = seconds(MachineLogic.seconds(spec, m.level + 1, Machines)),
				})
				else t("machine.upgradeHint", {
					cap = math.floor(spec.units * nextLevel.units),
					seconds = seconds(MachineLogic.seconds(spec, m.level + 1, Machines)),
				}),
			13,
			12,
			UDim.new(0.56, -16),
			Theme.colors.textMuted
		)
		hint.TextWrapped = true
		local b = Theme.button(up, "Upgrade", Theme.colors.gold)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -4, 0.5, 0)
		b.Size = UDim2.new(0.44, 0, 0, 42)
		b.TextSize = 14
		b.TextWrapped = true
		b.Text = t("machine.upgrade", { level = m.level + 1, amount = money(m.upgrade) })
		b.Activated:Connect(function()
			Net.fire("MachineAction", pid, "upgrade")
		end)
	else
		text(up, t("machine.maxLevel"), 15, 12, UDim.new(1, -24), Theme.colors.gold, true)
	end

	if #m.slots > 0 then
		heading(one, t("machine.products"))
	end
	for k, slot in m.slots do
		local r = row(one, 46, Theme.colors.panel)
		local label = if slot.p
			then t("machine.slotLine", { name = productName(slot.p), u = slot.u, cap = m.cap })
			elseif slot.f then t("machine.slotWait", { n = k, name = productName(slot.f) })
			else t("machine.slotEmpty", { n = k })
		local l = text(
			r,
			label,
			15,
			12,
			UDim.new(1, -214),
			if slot.p then Theme.colors.text else Theme.colors.negative
		)
		l.Size = UDim2.new(1, -214, 0, 28)
		-- Barra de estoque do espaço.
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.BorderSizePixel = 0
		bar.BackgroundColor3 = Theme.colors.background
		bar.Position = UDim2.fromOffset(12, 32)
		bar.Size = UDim2.new(1, -214, 0, 6)
		Theme.corner(bar, 3)
		bar.Parent = r
		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.BorderSizePixel = 0
		fill.Size = UDim2.fromScale(math.clamp(slot.u / m.cap, 0, 1), 1)
		fill.BackgroundColor3 = if slot.u / m.cap > 0.25
			then Theme.colors.positive
			else Theme.colors.negative
		Theme.corner(fill, 3)
		fill.Parent = bar
		local b = Theme.button(r, `Pick{k}`, Theme.colors.panelLight)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -4, 0.5, 0)
		b.Size = UDim2.fromOffset(186, 38)
		b.TextSize = 13
		b.TextTruncate = Enum.TextTruncate.AtEnd
		b.Text = if slot.f
			then t("store.assign", { name = productName(slot.f) })
			else t("store.assignFree")
		b.Activated:Connect(function()
			picking = k
			MachineController.render()
		end)
	end

	heading(one, t("machine.history"))
	local function line(name: string, x: any)
		local r = row(one, 30, Theme.colors.panel)
		text(r, name, 14, 12, UDim.new(0.35, -12))
		local l = text(
			r,
			t(
				if m.price then "machine.histPlay" else "machine.histLine",
				{ n = x.n, revenue = money(x.r), profit = money(profit(x)) }
			),
			14,
			0,
			UDim.new(0.65, -12),
			Theme.colors.textMuted
		)
		l.Position = UDim2.fromScale(0.35, 0)
		l.TextXAlignment = Enum.TextXAlignment.Right
	end
	local today = math.floor(Workspace:GetServerTimeNow()) // 86400
	for i = #m.days, 1, -1 do
		local ago = math.max(0, today - m.days[i].d)
		line(t(if ago <= 1 then `machine.day{ago}` else "machine.dayN", { n = ago }), m.days[i])
	end
	line(t("machine.total"), m.total)
end

local function renderAll()
	clear(all)
	order = 0
	local list = machines()
	if #list == 0 then
		local l =
			text(row(all, 60), t("machine.none"), 16, 0, UDim.new(1, 0), Theme.colors.textMuted)
		l.TextWrapped = true
		return
	end
	local best: any = nil
	for _, m in list do
		if profit(m.week) > (if best then profit(best.week) else 0) then
			best = m
		end
	end
	if best then
		text(
			row(all, 30),
			t("machine.best", { name = nameOf(best), amount = money(profit(best.week)) }),
			16,
			0,
			UDim.new(1, 0),
			Theme.colors.gold,
			true
		)
	end
	text(row(all, 20), t("machine.rank"), 13, 0, UDim.new(1, 0), Theme.colors.textMuted)
	for _, group in Machines.GROUPS :: any do
		local inside, sum = {}, 0
		for _, m in list do
			if group.kinds[Machines.LIST[m.item].kind] then
				table.insert(inside, m)
				sum += profit(m.week)
			end
		end
		table.sort(inside, function(a: any, b: any): boolean
			if profit(a.week) ~= profit(b.week) then
				return profit(a.week) > profit(b.week)
			end
			return a.pid < b.pid
		end)
		if #inside > 0 then
			heading(
				all,
				t("machine.groupLine", {
					name = t(`machine.group.{group.id}`),
					n = #inside,
					amount = money(sum),
				})
			)
		end
		for _, m in inside do
			order += 1
			local b = Theme.button(all, `Open_{m.pid}`, Theme.colors.panel)
			b.LayoutOrder = order
			b.Size = UDim2.new(1, -8, 0, 46)
			local name = text(b, nameOf(m), 15, 12, UDim.new(0.36, -12), nil, true)
			name.Active = false
			local units, cap = stockOf(m)
			local detail = text(
				b,
				if m.price
					then t("machine.rowPlay", {
						price = money(m.price),
						amount = money(profit(m.week)),
					})
					else t("machine.row", {
						u = units,
						cap = cap,
						amount = money(profit(m.week)),
					}),
				13,
				0,
				UDim.new(0.46, 0),
				Theme.colors.textMuted
			)
			detail.Position = UDim2.fromScale(0.36, 0)
			local s = text(
				b,
				t(`machine.status.{m.status}`),
				14,
				0,
				UDim.new(0.18, -12),
				statusColor(m.status),
				true
			)
			s.Position = UDim2.fromScale(0.82, 0)
			s.TextXAlignment = Enum.TextXAlignment.Right
			local pid = m.pid
			b.Activated:Connect(function()
				MachineController.open(pid)
			end)
		end
	end
end

function MachineController.render()
	if panel.tab == "one" then
		renderOne()
	else
		renderAll()
	end
end

-- pid: abre o painel daquela máquina; sem ele, a lista.
function MachineController.open(pid: string?)
	picking = nil
	selected = pid or selected
	panel.open(if pid then "one" else "all")
end

function MachineController.init()
	panel = Panel.new({
		name = "EmpireMachines",
		size = Vector2.new(780, 600),
		tabs = { { id = "one", icon = "🥤" }, { id = "all", icon = "📋" } },
		text = function(key)
			return t(key)
		end,
		title = "machine.title",
		tabKey = "machine.tab.",
		onOpen = function()
			HudController.setFocus(true)
		end,
		onHide = function()
			picking = nil
			HudController.setFocus(false)
		end,
		onTab = function()
			MachineController.render()
		end,
	})
	one = scroller(panel.pages.one, "One")
	all = scroller(panel.pages.all, "All")
end

function MachineController.start()
	StoreController.setMachinesOpen(function()
		MachineController.open(nil)
	end)
	for _, inst in CollectionService:GetTagged(Machines.TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(Machines.TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(Machines.TAG):Connect(remove)
	-- Só refaz as linhas quando algo daqui mudou: a lista não pula à toa.
	local last = ""
	ClientState.subscribe(function(state: any)
		-- Com o botão do mouse apertado, espera: refazer a lista perderia o clique.
		if
			not panel.isOpen()
			or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		then
			return
		end
		local store = state.store
		local now = HttpService:JSONEncode({
			state.locale,
			state.machines or {},
			store and store.crew or {},
		})
		if now ~= last then
			last = now
			panel.refresh()
			MachineController.render()
		end
	end)
	-- Aviso de E troca entre "Repor" e "Gerenciar" conforme a mão.
	task.spawn(function()
		while true do
			task.wait(0.5)
			for model in known do
				if model.Parent then
					control(model)
				end
			end
		end
	end)
end

return MachineController
