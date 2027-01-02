--!strict
--[[
	RecipeMenuController: cardápio das estações de receita (açaí, sorvete,
	lanches, pratos).

	"Cardápio": tamanhos, sabores e complementos por categoria, cada um com
	preço oficial, margem, quanto ainda sai e o botão que liga ou desliga.
	"Estoque": cada ingrediente em litros, quilos ou unidades e quantos pedidos
	rende, na estação e por caixa do fornecedor.
	Só envia intenções (SetMenuItem); o servidor confere. Preço não se muda aqui.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local RecipeLogic = require(ReplicatedStorage.Shared.Logic.RecipeLogic)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Net = require(script.Parent.Parent.Net)
local Panel = require(script.Parent.Parent.UI.Panel)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)
local StoreController = require(script.Parent.StoreController)

local RecipeMenuController = {}

local panel: Panel.Panel
local lists: { [string]: ScrollingFrame } = {}
local selected: string? = nil
local order = 0

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

-- "350 ml", "6,2 L", "1,5 kg", "40"
local function amount(key: string, q: number): string
	local unit = RecipeLogic.unitOf(key)
	if unit == "un" then
		return Format.integer(q, ClientState.locale())
	elseif q >= 1000 then
		return `{Format.decimal(q / 1000, ClientState.locale())} {if unit == "ml" then "L" else "kg"}`
	end
	return `{Format.integer(q, ClientState.locale())} {unit}`
end

local function text(
	parent: Instance,
	value: string,
	size: number,
	x: UDim,
	width: UDim,
	color: Color3?,
	bold: boolean?
): TextLabel
	local font = if bold then Theme.fonts.bold else Theme.fonts.body
	local l = Theme.label(parent, "Text", size, font, color)
	l.Position = UDim2.new(x, UDim.new())
	l.Size = UDim2.new(width, UDim.new(1, 0))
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

local function heading(parent: Instance, value: string, hint: string?)
	text(row(parent, 26), value, 17, UDim.new(0, 0), UDim.new(1, 0), Theme.colors.gold, true)
	if hint then
		text(row(parent, 18), hint, 13, UDim.new(0, 0), UDim.new(1, 0), Theme.colors.textMuted)
	end
end

local function stations(): { any }
	local state = ClientState.get()
	local store = state and (state :: any).store
	return (store and store.stations) or {}
end

-- Estação aberta e o número dela entre as iguais.
local function current(): (any, number)
	local n: { [string]: number } = {}
	for _, st in stations() do
		n[st.menu] = (n[st.menu] or 0) + 1
		if st.pid == selected then
			return st, n[st.menu]
		end
	end
	return nil, 0
end

local function ingredientName(key: string): string
	local p = Products.ingredientFor(key)
	return if p then `{p.icon} {t(`product.{p.id}`)}` else key
end

local function renderMenu(list: ScrollingFrame, st: any, menu: any)
	local off: { [string]: boolean } = {}
	for _, id in st.off do
		off[id] = true
	end
	local function option(id: string, name: string, detail: string, ready: boolean)
		local r = row(list, 46, true)
		text(r, name, 15, UDim.new(0, 12), UDim.new(0.3, -12), nil, true)
		text(
			r,
			detail,
			13,
			UDim.new(0.3, 6),
			UDim.new(0.7, -132),
			if ready then Theme.colors.textMuted else Theme.colors.negative
		)
		local on = not off[id]
		local b = Theme.button(
			r,
			`Toggle_{id}`,
			if on then Theme.colors.action else Theme.colors.panelLight
		)
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -4, 0.5, 0)
		b.Size = UDim2.fromOffset(112, 38)
		b.TextSize = 14
		b.Text = t(if on then "store.menuOn" else "store.menuOff")
		local pid = st.pid
		b.Activated:Connect(function()
			Net.fire("SetMenuItem", pid, id, not on)
		end)
	end

	local flavorsOn: { any } = {}
	for _, f in menu.flavors or {} do
		if not off[f] then
			table.insert(flavorsOn, f)
		end
	end
	if not menu.flavors then
		flavorsOn = { false }
	end
	heading(list, t("recipeMenu.sizes"), t("recipeMenu.sizesHint"))
	for _, size in menu.sizes do
		local n = 0
		for _, f in flavorsOn do
			n = math.max(n, RecipeLogic.servings(st.stock, menu, size.id, f or nil))
		end
		local cost = RecipeLogic.cost(menu, { size = size.id })
		option(
			size.id,
			t(`product.{size.id}`),
			t(if n > 0 then "recipeMenu.sizeLine" else "recipeMenu.sizeOut", {
				price = money(size.price),
				margin = math.floor((1 - cost / size.price) * 100 + 0.5),
				n = n,
			}),
			n > 0
		)
	end

	if menu.flavors then
		heading(list, t("recipeMenu.flavors"), t("recipeMenu.flavorsHint"))
		for _, id in menu.flavors do
			local have = st.stock[id] or 0
			local more = RecipeLogic.price(menu, { size = menu.ref, flavor = id })
				- RecipeLogic.price(menu, { size = menu.ref })
			local key = if have <= 0
				then "recipeMenu.outOf"
				elseif more > 0 then "recipeMenu.flavorLine"
				else "recipeMenu.flavorFree"
			option(
				id,
				t(`recipe.flavor.{id}`),
				t(key, {
					price = money(more),
					size = t(`product.{menu.ref}`),
					have = amount(id, have),
				}),
				have > 0
			)
		end
	end

	heading(
		list,
		t("recipeMenu.extras"),
		t("recipeMenu.extrasHint", {
			n = menu.extraPicks or 1,
			grams = RecipeLogic.EXTRA_GRAMS,
			price = money(math.floor(RecipeLogic.EXTRA_GRAMS * menu.extraPrice + 0.5)),
		})
	)
	local extras = {}
	for id in menu.extras do
		table.insert(extras, { id = id, name = t(`recipe.extra.{id}`) })
	end
	table.sort(extras, function(a, b): boolean
		return Format.searchKey(a.name) < Format.searchKey(b.name)
	end)
	for _, e in extras do
		local have = st.stock[e.id] or 0
		option(
			e.id,
			e.name,
			t(if have > 0 then "recipeMenu.extraLine" else "recipeMenu.outOf", {
				have = amount(e.id, have),
				n = have // RecipeLogic.EXTRA_GRAMS,
			}),
			have > 0
		)
	end
end

local function renderStock(list: ScrollingFrame, st: any, menu: any)
	local groups = { base = {}, flavors = {}, extras = {} } :: { [string]: { string } }
	local seen: { [string]: boolean } = {}
	local function put(group: string, key: string)
		if not seen[key] then
			seen[key] = true
			table.insert(groups[group], key)
		end
	end
	for _, size in menu.sizes do
		for key in size.base do
			put("base", key)
		end
	end
	table.sort(groups.base)
	for _, size in menu.sizes do
		put("base", size.cup)
	end
	for _, id in menu.flavors or {} do
		put("flavors", id)
	end
	for id in menu.extras do
		put("extras", id)
	end
	table.sort(groups.extras)
	for _, group in { "base", "flavors", "extras" } do
		if #groups[group] > 0 then
			heading(list, t(`recipeMenu.{group}`))
		end
		for _, key in groups[group] do
			local have = st.stock[key] or 0
			local cap = (Store.STATION_CAP :: any)[key] or 0
			local portion, sizeId = RecipeLogic.portion(menu, key)
			local product = Products.ingredientFor(key) :: any
			local box = if product then product.unitsPerBox * product.ingredient.per else 0
			local what = if sizeId then t(`product.{sizeId}`) else t("recipeMenu.portion")
			local r = row(list, 46, true)
			text(r, ingredientName(key), 15, UDim.new(0, 12), UDim.new(0.4, -12), nil, true)
			text(
				r,
				t("recipeMenu.have", { have = amount(key, have), cap = amount(key, cap) }),
				14,
				UDim.new(0.4, 6),
				UDim.new(0.22, -6),
				if have < portion
					then Theme.colors.negative
					elseif have < cap * 0.25 then Theme.colors.gold
					else Theme.colors.positive
			)
			local yield = text(
				r,
				t("recipeMenu.yield", { n = have // portion, box = box // portion, what = what }),
				13,
				UDim.new(0.62, 6),
				UDim.new(0.38, -14),
				Theme.colors.textMuted
			)
			yield.TextWrapped = true
		end
	end
end

function RecipeMenuController.render()
	local list = lists[panel.tab]
	for _, c in list:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	order = 0
	local st, n = current()
	local menu = st and (RecipeLogic.MENUS :: any)[st.menu]
	if not menu then
		text(
			row(list, 40),
			t("recipeMenu.gone"),
			16,
			UDim.new(0, 0),
			UDim.new(1, 0),
			Theme.colors.textMuted
		)
		return
	end
	text(
		row(list, 28),
		t("machine.name", { name = t(`store.station.{st.menu}`), n = n }),
		19,
		UDim.new(0, 0),
		UDim.new(1, 0),
		nil,
		true
	)
	if panel.tab == "menu" then
		renderMenu(list, st, menu)
	else
		renderStock(list, st, menu)
	end
end

function RecipeMenuController.open(pid: string, tab: string?)
	selected = pid
	panel.open(tab or "menu")
end

function RecipeMenuController.init()
	panel = Panel.new({
		name = "EmpireRecipeMenu",
		size = Vector2.new(780, 600),
		tabs = { { id = "menu", icon = "📋" }, { id = "stock", icon = "📦" } },
		text = function(key)
			return t(key)
		end,
		title = "store.menu",
		tabKey = "recipeMenu.tab.",
		onOpen = function()
			HudController.setFocus(true)
		end,
		onHide = function()
			HudController.setFocus(false)
		end,
		onTab = function()
			RecipeMenuController.render()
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

function RecipeMenuController.start()
	StoreController.setMenuOpen(RecipeMenuController.open)
	-- Só refaz as linhas quando algo daqui mudou, e nunca no meio de um clique.
	local last = ""
	ClientState.subscribe(function(state: any)
		if
			not panel.isOpen()
			or UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1)
		then
			return
		end
		local now = HttpService:JSONEncode({ state.locale, (current()) or {} })
		if now ~= last then
			last = now
			panel.refresh()
			RecipeMenuController.render()
		end
	end)
end

return RecipeMenuController
