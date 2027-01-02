--!strict
--[[
	OvenController: painel de produção da padaria e o forno aceso no mundo.

	"Fornadas e receitas": o que está no forno (com contagem), e as receitas por
	categoria com rendimento, tempo, preço tabelado, custo e lucro bruto.
	"Ingredientes": quanto há de cada um e em que receitas entra.
	Só envia intenções (BakeryAction); o servidor confere.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Bakery = require(ReplicatedStorage.Shared.Config.Bakery)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local BakeryLogic = require(ReplicatedStorage.Shared.Logic.BakeryLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local RecipeLogic = require(ReplicatedStorage.Shared.Logic.RecipeLogic)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Net = require(script.Parent.Parent.Net)
local Panel = require(script.Parent.Parent.UI.Panel)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)
local StoreController = require(script.Parent.StoreController)

local OvenController = {}

local panel: Panel.Panel
local lists: { [string]: ScrollingFrame } = {}
local selected: string? = nil
local order = 0
-- Contagens na tela: { etiqueta, hora em que fica pronta }.
local clocks: { { label: TextLabel, ends: number } } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function amount(key: string, q: number): string
	local unit = if key == "bk_egg" then "un" else RecipeLogic.unitOf(key)
	if unit == "un" then
		return Format.integer(q, ClientState.locale())
	elseif q >= 1000 then
		return `{Format.decimal(q / 1000, ClientState.locale())} kg`
	end
	return `{Format.integer(q, ClientState.locale())} g`
end

local function productName(id: string): string
	local p = Products.get(id)
	return if p then `{p.icon} {t(`product.{id}`)}` else id
end

local function ingredientName(key: string): string
	local p = Products.ingredientFor(key)
	return if p then productName(p.id) else key
end

local function label(parent: Instance, value: string, size: number, color: Color3?, bold: boolean?)
	local font = if bold then Theme.fonts.bold else Theme.fonts.body
	local l = Theme.label(parent, "Text", size, font, color)
	l.TextWrapped = false
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.Text = value
	return l
end

local function row(parent: Instance, height: number, filled: boolean?): Frame
	order += 1
	local f = Instance.new("Frame")
	f.Name = `Row{order}`
	f.LayoutOrder = order
	f.Size = UDim2.new(1, -8, 0, height)
	f.BackgroundColor3 = Theme.colors.panel
	f.BackgroundTransparency = if filled then 0 else 1
	Theme.corner(f, 10)
	f.Parent = parent
	return f
end

local function line(parent: Instance, value: string, size: number, color: Color3?, bold: boolean?)
	local l = label(row(parent, size + 8), value, size, color, bold)
	l.Size = UDim2.fromScale(1, 1)
	return l
end

-- Botão à direita da linha; slot 1 é o da ponta.
local function action(parent: Instance, name: string, text: string, color: Color3, slot: number)
	local b = Theme.button(parent, name, color)
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -6 - (slot - 1) * 150, 0.5, 0)
	b.Size = UDim2.fromOffset(if slot == 1 then 144 else 104, Theme.TOUCH_MIN)
	b.TextSize = 14
	b.Text = text
	return b
end

local function current(): any
	local state = ClientState.get() :: any
	for _, oven in (state and state.ovens) or {} do
		if oven.pid == selected then
			return oven
		end
	end
	return nil
end

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function seconds(ends: number): number
	return math.max(0, math.ceil(ends - serverNow()))
end

local function renderBake(list: ScrollingFrame, oven: any)
	local spec = Bakery.OVENS[oven.item]
	local state = ClientState.get() :: any
	local pid = oven.pid
	line(
		list,
		`{t("oven.now")} · {t("oven.slots", { n = #oven.jobs, max = spec.slots })}`,
		17,
		Theme.colors.gold,
		true
	)
	for i = 1, spec.slots do
		local job = oven.jobs[i]
		local r = row(list, 52, true)
		local name = label(
			r,
			if job then productName(job.r) else t("oven.free"),
			16,
			if job then nil else Theme.colors.textMuted,
			job ~= nil
		)
		name.Position = UDim2.fromOffset(12, 0)
		name.Size = UDim2.new(0.5, -12, 1, 0)
		if job then
			local when =
				label(r, "", 15, if job.ready then Theme.colors.positive else Theme.colors.gold)
			when.Position = UDim2.fromScale(0.5, 0)
			when.Size = UDim2.new(0.5, -160, 1, 0)
			if job.ready then
				local p = Products.get(job.r)
				when.Text = t("oven.ready", { n = if p then p.unitsPerBox else 0 })
				action(r, `Take_{i}`, t("oven.take"), Theme.colors.action, 1).Activated:Connect(
					function()
						Net.fire("BakeryAction", pid, "take", job.r)
					end
				)
			else
				when.Text = t("oven.left", { s = seconds(job.ends) })
				table.insert(clocks, { label = when, ends = job.ends })
			end
		end
	end
	local baked, lost = 0, 0
	for _, n in (state.baked and state.baked.n) or {} do
		baked += n
	end
	for _, n in (state.baked and state.baked.lost) or {} do
		lost += n
	end
	line(list, t("oven.total", { n = baked, lost = lost }), 14, Theme.colors.textMuted)
	local staff = state.store and state.store.staff
	if staff and (staff.baker or 0) <= 0 then
		line(list, t("oven.noBaker"), 14, Theme.colors.textMuted)
	end

	local off: { [string]: boolean } = {}
	for _, id in oven.off do
		off[id] = true
	end
	for _, group in Bakery.GROUPS do
		if spec.groups[group] then
			line(list, t(`oven.group.{group}`), 17, Theme.colors.gold, true)
			for _, recipe in Bakery.RECIPES do
				if recipe.group ~= group then
					continue
				end
				local p = Products.get(recipe.id) :: Products.Product
				local cost = BakeryLogic.cost(recipe, Products)
				local r = row(list, 74, true)
				local name = label(r, productName(recipe.id), 16, nil, true)
				name.Position = UDim2.fromOffset(12, 6)
				name.Size = UDim2.new(1, -280, 0, 20)
				local numbers = label(
					r,
					t("oven.recipe", {
						n = p.unitsPerBox,
						s = math.ceil(recipe.seconds / spec.speed),
						price = money(p.refPrice),
						cost = money(math.floor(cost + 0.5)),
						profit = money(math.floor(p.refPrice * p.unitsPerBox - cost + 0.5)),
					}),
					13,
					Theme.colors.textMuted
				)
				numbers.Position = UDim2.fromOffset(12, 28)
				numbers.Size = UDim2.new(1, -280, 0, 18)
				local n = BakeryLogic.batches(oven.stock, recipe)
				local have = oven.have[recipe.id] or 0
				local missing = {}
				for key, q in recipe.needs do
					if (oven.stock[key] or 0) < q then
						table.insert(
							missing,
							t(`product.{(Products.ingredientFor(key) :: any).id}`)
						)
					end
				end
				table.sort(missing)
				local status = label(
					r,
					if n > 0
						then t("oven.can", { n = n, have = have })
						else t(
							"oven.missing",
							{ list = table.concat(missing, ", "), have = have }
						),
					13,
					if n > 0 then Theme.colors.positive else Theme.colors.negative
				)
				status.Position = UDim2.fromOffset(12, 48)
				status.Size = UDim2.new(1, -280, 0, 18)
				local on = not off[recipe.id]
				-- Padeiro ligado, mas sem onde pôr: diz por que ele não assa.
				if on and not oven.homes[recipe.id] then
					status.Text = `{status.Text} · {t("oven.noDisplay")}`
					status.TextColor3 = Theme.colors.gold
				end
				action(
					r,
					`Auto_{recipe.id}`,
					t(if on then "oven.auto" else "oven.autoOff"),
					if on then Theme.colors.actionDark else Theme.colors.panelLight,
					1
				).Activated:Connect(function()
					Net.fire("BakeryAction", pid, if on then "off" else "on", recipe.id)
				end)
				local ready = n > 0 and #oven.jobs < spec.slots
				action(
					r,
					`Bake_{recipe.id}`,
					t("oven.bake"),
					if ready then Theme.colors.action else Theme.colors.panelLight,
					2
				).Activated:Connect(function()
					-- O servidor responde o motivo quando não dá.
					Net.fire("BakeryAction", pid, "start", recipe.id)
				end)
			end
		end
	end
end

local function renderStock(list: ScrollingFrame, oven: any)
	local spec = Bakery.OVENS[oven.item]
	local keys = {}
	for key in Bakery.CAP do
		if BakeryLogic.uses(spec, key, Bakery) then
			table.insert(keys, {
				key = key,
				name = ingredientName(key),
				sort = Format.searchKey(t(`product.{(Products.ingredientFor(key) :: any).id}`)),
			})
		end
	end
	table.sort(keys, function(a, b): boolean
		return a.sort < b.sort
	end)
	for _, k in keys do
		local have, cap = oven.stock[k.key] or 0, Bakery.CAP[k.key]
		local need, names = 0, {}
		for _, recipe in Bakery.RECIPES do
			if spec.groups[recipe.group] and recipe.needs[k.key] then
				need = math.max(need, recipe.needs[k.key])
				table.insert(names, t(`product.{recipe.id}`))
			end
		end
		local r = row(list, 52, true)
		local name = label(r, k.name, 15, nil, true)
		name.Position = UDim2.fromOffset(12, 5)
		name.Size = UDim2.new(0.6, -12, 0, 20)
		local uses = label(
			r,
			t("oven.useIn", { list = table.concat(names, ", ") }),
			13,
			Theme.colors.textMuted
		)
		uses.Position = UDim2.fromOffset(12, 27)
		uses.Size = UDim2.new(1, -24, 0, 18)
		local stock = label(
			r,
			t("recipeMenu.have", { have = amount(k.key, have), cap = amount(k.key, cap) }),
			15,
			if have < need
				then Theme.colors.negative
				elseif have < cap * 0.25 then Theme.colors.gold
				else Theme.colors.positive,
			true
		)
		stock.Position = UDim2.new(0.6, 0, 0, 5)
		stock.Size = UDim2.new(0.4, -12, 0, 20)
		stock.TextXAlignment = Enum.TextXAlignment.Right
	end
end

function OvenController.render()
	local list = lists[panel.tab]
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	order = 0
	table.clear(clocks)
	local oven = current()
	if not oven or not Bakery.OVENS[oven.item] then
		line(list, t("notify.bakery.not_oven"), 16, Theme.colors.textMuted)
		return
	end
	line(list, t("machine.name", { name = t(`item.{oven.item}`), n = oven.num }), 19, nil, true)
	if panel.tab == "bake" then
		renderBake(list, oven)
	else
		renderStock(list, oven)
	end
end

function OvenController.open(pid: string, tab: string?)
	selected = pid
	panel.open(tab or "bake")
end

function OvenController.init()
	panel = Panel.new({
		name = "EmpireOven",
		size = Vector2.new(900, 620),
		tabs = { { id = "bake", icon = "🍞" }, { id = "stock", icon = "📦" } },
		text = function(key)
			return t(key)
		end,
		title = "oven.title",
		tabKey = "oven.tab.",
		help = "bakery",
		onOpen = function()
			HudController.setFocus(true)
		end,
		onHide = function()
			HudController.setFocus(false)
		end,
		onTab = function()
			OvenController.render()
		end,
	})
	for id, page in panel.pages do
		local s = Instance.new("ScrollingFrame")
		s.Name = "List"
		s.BackgroundTransparency = 1
		s.BorderSizePixel = 0
		s.Size = UDim2.fromScale(1, 1)
		s.ScrollBarThickness = 5
		s.ScrollingDirection = Enum.ScrollingDirection.Y
		s.AutomaticCanvasSize = Enum.AutomaticSize.Y
		s.CanvasSize = UDim2.new()
		s.Parent = page
		local layout = Instance.new("UIListLayout")
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Padding = UDim.new(0, 6)
		layout.Parent = s
		lists[id] = s
	end
end

function OvenController.start()
	StoreController.setOvenOpen(OvenController.open)
	-- Só refaz as linhas quando algo daqui mudou, e nunca no meio de um clique.
	-- A hora de ficar pronta oscila décimos a cada sincronização: fora da conta.
	local last = ""
	ClientState.subscribe(function(state: any)
		if
			not panel.isOpen()
			or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		then
			return
		end
		local oven = current()
		local jobs = {}
		for i, job in if oven then oven.jobs else {} do
			jobs[i] = { job.r, job.ready, math.floor(job.ends / 2 + 0.5) }
		end
		local now = HttpService:JSONEncode({
			state.locale,
			if oven then { oven.pid, oven.stock, oven.off, oven.have, oven.homes } else {},
			jobs,
			state.baked or {},
			state.store and state.store.staff and state.store.staff.baker or 0,
		})
		if now ~= last then
			last = now
			panel.refresh()
			OvenController.render()
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < 0.5 then
			return
		end
		acc = 0
		if panel.isOpen() then
			for _, c in clocks do
				c.label.Text = t("oven.left", { s = seconds(c.ends) })
			end
		end
	end)
end

return OvenController
