--!strict
--[[
	SupplyList: aba Produtos do fornecedor.

	À esquerda, a árvore de categorias que abre e fecha. À direita, busca,
	ordem, filtros que se somam e UMA linha por produto, com a quantidade em
	unidades. São milhares de produtos: só as linhas à vista existem e elas
	são reaproveitadas ao rolar; a miniatura 3D nasce quando a rolagem para.
	Em tela estreita a árvore vira uma gaveta.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SupplyTree = require(ReplicatedStorage.Shared.Config.SupplyTree)
local OrderLogic = require(ReplicatedStorage.Shared.Logic.OrderLogic)
local SupplyBook = require(ReplicatedStorage.Shared.Logic.SupplyBook)
local SupplyIndex = require(ReplicatedStorage.Shared.Logic.SupplyIndex)
local Theme = require(script.Parent.Parent.UI.Theme)
local Kit = require(script.Parent.SupplyKit)
local Supply = require(script.Parent.SupplyStore)

local SupplyList = {}

local ROW = 60
local TREE_W = 206
local NARROW = 1080 -- abaixo disso a árvore vira gaveta
local QUICK = { 5, 50, 100 }
local t = Supply.t
local C = Theme.colors

-- Colunas fixas, da direita para a esquerda; o nome fica com o resto.
local COLS = {
	{ id = "total", w = 172 }, -- botão Adicionar, com o valor dentro
	{ id = "qty", w = 292 },
	{ id = "stock", w = 100 },
	{ id = "profit", w = 66 },
	{ id = "sell", w = 66 },
	{ id = "buy", w = 66 },
}

type Row = {
	frame: Frame,
	entry: SupplyIndex.Entry?,
	thumb: Instance?,
	thumbFor: string?,
	parts: { [string]: any },
}

function SupplyList.new(page: Frame, openSheet: (id: string) -> (), openCart: () -> ())
	local self = {}
	local node: string? = nil
	local open: { [string]: boolean } = { market = true }
	local rank: { [string]: number }? = nil
	local shown: { SupplyIndex.Entry } = {}
	local rows: { Row } = {}
	local wanted: { [string]: number } = {} -- quantidade digitada por produto
	local narrow = false
	local dirty = true

	-- ---------------------------------------------------------------- cabeçalho
	local top = Kit.frame(page, "Top")
	top.Size = UDim2.new(1, 0, 0, 44)
	local drawer = Kit.button(top, "Drawer", C.panelLight)
	drawer.Size = UDim2.fromOffset(130, 44)
	local search = Kit.input(top, "Search", 15)
	search.Font = Theme.fonts.body
	search.TextXAlignment = Enum.TextXAlignment.Left
	Theme.padding(search, 10)
	local cartButton = Kit.button(top, "Cart", C.gold, 15)
	cartButton.AnchorPoint = Vector2.new(1, 0)
	cartButton.Position = UDim2.fromScale(1, 0)
	cartButton.Size = UDim2.fromOffset(250, 44)
	Theme.onPress(cartButton, openCart)

	local filters = Kit.scroll(page, "Filters", true)
	filters.Position = UDim2.fromOffset(0, 50)
	filters.Size = UDim2.new(1, 0, 0, 36)
	Kit.list(filters, 6, true)
	local sortButton = Kit.chip(filters, "Sort", 36)
	sortButton.LayoutOrder = 0
	local clearButton = Kit.chip(filters, "All", 36)
	clearButton.LayoutOrder = 1
	local filterButtons: { [string]: TextButton } = {}
	for n, key in SupplyBook.FILTERS do
		local b = Kit.chip(filters, `Filter_{key}`, 36)
		b.LayoutOrder = n + 1
		Kit.press(b, function()
			Supply.toggleFilter(key)
		end)
		filterButtons[key] = b
	end
	Kit.press(clearButton, function()
		Supply.clearFilters()
	end)

	local sortMenu = Kit.frame(page, "SortMenu", C.panel)
	sortMenu.Visible = false
	sortMenu.ZIndex = 20
	sortMenu.Position = UDim2.fromOffset(0, 90)
	sortMenu.Size = UDim2.fromOffset(230, 0)
	sortMenu.AutomaticSize = Enum.AutomaticSize.Y
	sortMenu.Active = true
	Theme.corner(sortMenu, 10)
	Theme.stroke(sortMenu)
	Theme.padding(sortMenu, 6)
	Kit.list(sortMenu, 4)
	local sortButtons: { [string]: TextButton } = {}
	for n, key in { "default", table.unpack(SupplyBook.SORTS) } do
		local b = Kit.button(sortMenu, `Sort_{key}`, C.panelLight, 14)
		b.LayoutOrder = n
		b.Size = UDim2.new(1, 0, 0, 40)
		Kit.press(b, function()
			sortMenu.Visible = false
			Supply.setSort(if key == "default" then nil else key)
		end)
		sortButtons[key] = b
	end
	Kit.press(sortButton, function()
		sortMenu.Visible = not sortMenu.Visible
	end)

	-- ---------------------------------------------------------------- lista
	local body = Kit.frame(page, "Body")
	local head = Kit.frame(body, "Head")
	head.Size = UDim2.new(1, -8, 0, 20)
	local headLabels: { [string]: TextLabel } = {}
	local function column(parent: Instance, id: string, size: number, color: Color3?): TextLabel
		local right = 0
		for _, c in COLS do
			right += c.w
			if c.id == id then
				local l = Kit.line(parent, id, size, true, color)
				l.AnchorPoint = Vector2.new(0, 0)
				l.Position = UDim2.new(1, -right, 0, 0)
				l.Size = UDim2.new(0, c.w - 8, 1, 0)
				return l
			end
		end
		error(id)
	end
	local fixed = 0
	for _, c in COLS do
		fixed += c.w
		headLabels[c.id] = column(head, c.id, 12, C.textMuted)
	end
	local headName = Kit.line(head, "product", 12, true, C.textMuted)
	headName.Position = UDim2.fromOffset(58, 0)
	headName.Size = UDim2.new(1, -fixed - 58, 1, 0)

	local scroll = Kit.scroll(body, "Products")
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	scroll.Position = UDim2.fromOffset(0, 22)
	scroll.Size = UDim2.new(1, 0, 1, -22)
	local empty = Kit.paragraph(body, "Empty", 15, false, C.textMuted)
	empty.Position = UDim2.fromOffset(12, 60)
	empty.Size = UDim2.new(1, -24, 0, 0)

	local bindQuantity: (row: Row) -> ()

	local function setWanted(row: Row, n: number)
		local e = row.entry
		if e then
			wanted[e.id] = math.clamp(n, 0, OrderLogic.MAX_UNITS)
			bindQuantity(row)
		end
	end

	local function newRow(n: number): Row
		local f = Kit.frame(scroll, `Row{n}`, C.panel)
		f.Size = UDim2.new(1, -8, 0, ROW - 4)
		Theme.corner(f, 8)
		local row: Row = { frame = f, entry = nil, thumb = nil, thumbFor = nil, parts = {} }
		local p = row.parts
		-- Tocar na linha abre a ficha.
		p.hit = Instance.new("TextButton")
		p.hit.Name = "Open"
		p.hit.BackgroundTransparency = 1
		p.hit.Text = ""
		p.hit.Size = UDim2.new(1, -(172 + 292), 1, 0)
		p.hit.ZIndex = 3
		p.hit.Parent = f
		Kit.press(p.hit, function()
			if row.entry then
				openSheet(row.entry.id)
			end
		end)
		p.icon = Theme.label(f, "Icon", 24)
		p.icon.Size = UDim2.fromOffset(48, 48)
		p.icon.Position = UDim2.fromOffset(4, 4)
		p.icon.TextXAlignment = Enum.TextXAlignment.Center
		p.star = Theme.label(f, "Star", 14, Theme.fonts.bold, C.gold)
		p.star.Position = UDim2.fromOffset(4, 2)
		p.star.Size = UDim2.fromOffset(16, 16)
		p.star.ZIndex = 4
		p.star.Text = "★"
		-- Nome em até duas linhas: há marcas do mesmo produto em sequência.
		p.name = Kit.line(f, "Title", 13, true)
		p.name.TextWrapped = true
		p.name.Position = UDim2.fromOffset(58, 4)
		p.name.Size = UDim2.new(1, -fixed - 64, 0, 32)
		p.info = Kit.line(f, "Info", 11, false, C.textMuted)
		p.info.Position = UDim2.fromOffset(58, 37)
		p.info.Size = UDim2.new(1, -fixed - 60, 0, 15)
		for _, id in { "buy", "sell", "profit", "stock" } do
			local l = column(f, id, 14)
			l.TextWrapped = true
			p[id] = l
		end
		p.stock.TextSize = 12
		p.stock.Font = Theme.fonts.body
		p.buy.TextColor3 = C.gold
		p.profit.TextColor3 = C.positive
		p.profit.TextSize = 13
		-- Quantidade: - [campo] + | 5 50 100 | limpar
		local qty = Kit.frame(f, "Quantity")
		qty.Position = UDim2.new(1, -(172 + 292), 0, 6)
		qty.Size = UDim2.fromOffset(284, 44)
		local x = 0
		local function step(name: string, text: string, w: number, act: () -> ()): TextButton
			local b = Kit.button(qty, name, C.panelLight, 14)
			b.Position = UDim2.fromOffset(x, 0)
			b.Size = UDim2.fromOffset(w, 44)
			b.Text = text
			Kit.press(b, act)
			x += w + 3
			return b
		end
		step("Less", "−", 36, function()
			setWanted(row, (wanted[(row.entry :: any).id] or 0) - 1)
		end)
		p.field = Kit.input(qty, "Field", 15)
		p.field.BackgroundColor3 = C.background
		p.field.Position = UDim2.fromOffset(x, 0)
		p.field.Size = UDim2.fromOffset(58, 44)
		p.field.PlaceholderText = "0"
		p.field:GetPropertyChangedSignal("Text"):Connect(function()
			local e = row.entry
			if e and p.field:IsFocused() then
				wanted[e.id] = math.min(Kit.number(p.field.Text), OrderLogic.MAX_UNITS)
				bindQuantity(row)
			end
		end)
		p.field.FocusLost:Connect(function(enter)
			if row.entry then
				bindQuantity(row)
				if enter then
					self.add(row.entry.id)
				end
			end
		end)
		x += 61
		step("More", "+", 36, function()
			setWanted(row, (wanted[(row.entry :: any).id] or 0) + 1)
		end)
		for _, units in QUICK do
			step(`Quick{units}`, `+{units}`, 38, function()
				setWanted(row, (wanted[(row.entry :: any).id] or 0) + units)
			end)
		end
		p.reset = step("Reset", "×", 26, function()
			setWanted(row, 0)
		end)
		p.add = Kit.button(f, "Add", C.action, 14)
		-- Largo e encostado na quantidade: o teste na tela perdeu os cliques de
		-- um botão pequeno no canto direito.
		p.add.Position = UDim2.new(1, -172, 0, 6)
		p.add.Size = UDim2.fromOffset(166, 44)
		p.add.TextWrapped = true
		Kit.press(p.add, function()
			if row.entry then
				self.add(row.entry.id)
			end
		end)
		return row
	end

	function self.add(id: string)
		-- Sem quantidade escolhida, entra uma unidade: o botão nunca fica mudo.
		local units = math.max(wanted[id] or 0, 1)
		if Supply.setUnits(id, Supply.units(id) + units) then
			wanted[id] = nil
		end
		self.refreshRows()
	end

	bindQuantity = function(row: Row)
		local e = row.entry
		if not e then
			return
		end
		local p = row.parts
		local units = wanted[e.id] or 0
		if not p.field:IsFocused() then
			p.field.Text = if units > 0 then tostring(units) else ""
		end
		local inCart = Supply.units(e.id)
		local locked = e.product.unlockLevel > (Supply.shop().level or 1)
		p.reset.Visible = units > 0
		local label = if locked
			then t("supply.row.level", { n = e.product.unlockLevel })
			else t("supply.row.add")
		if units > 0 then
			label ..= `\n{Supply.money(OrderLogic.goods(e.product, units))}`
		elseif inCart > 0 then
			label ..= `\n{t("supply.row.inCart", { n = Supply.int(inCart) })}`
		end
		p.add.Text = label
		p.add.BackgroundColor3 = if units > 0 and not locked then C.action else C.panelLight
	end

	local function bindRow(row: Row, e: SupplyIndex.Entry, y: number)
		local p = row.parts
		row.entry = e
		row.frame.Position = UDim2.fromOffset(0, y)
		row.frame.Visible = true
		if row.thumbFor ~= e.id then
			if row.thumb then
				row.thumb:Destroy()
				row.thumb, row.thumbFor = nil, nil
			end
			p.icon.Text = e.product.icon or "📦"
		end
		p.star.Visible = Supply.book.fav[e.id] == true
		p.name.Text = e.title
		local sub = t(`supplycat.{e.at}`)
		local box = t("supply.row.perBox", { n = e.product.unitsPerBox })
		p.info.Text = `{if e.brand then e.brand .. " · " else ""}{box} · {sub}`
		p.buy.Text = Supply.unitMoney(e.cost)
		p.sell.Text = Supply.unitMoney(e.product.refPrice)
		p.profit.Text = `{Supply.unitMoney(e.gain)}\n{math.floor(e.margin * 100 + 0.5)}%`
		local h = Supply.have()[e.id]
		p.stock.Text = if SupplyIndex.total(h) == 0
			then t("supply.row.none")
			else t("supply.row.stock", {
				shelf = Supply.int((h :: any).shelf),
				storage = Supply.int((h :: any).storage + (h :: any).dock),
				transit = Supply.int((h :: any).transit),
			})
		p.stock.TextColor3 = if SupplyIndex.total(h) == 0 then C.textMuted else C.text
		bindQuantity(row)
	end

	-- Miniaturas: duas por quadro, só das linhas que ficaram na tela.
	local thumbing = false
	local function fillThumbs()
		if thumbing then
			return
		end
		thumbing = true
		task.spawn(function()
			while true do
				task.wait(0.05)
				local made = 0
				for _, row in rows do
					local e = row.entry
					if e and row.frame.Visible and row.thumbFor ~= e.id and made < 2 then
						row.thumbFor = e.id
						row.thumb = Kit.goods(
							row.frame,
							e.product,
							UDim2.fromOffset(48, 48),
							UDim2.fromOffset(4, 4)
						)
						if row.thumb then
							row.parts.icon.Text = ""
						end
						made += 1
					end
				end
				if made == 0 or not page.Visible then
					break
				end
			end
			thumbing = false
		end)
	end

	function self.refreshRows()
		-- A rolagem vem em pixels de tela; as linhas, na escala do painel.
		local ratio = 1
		local canvas = #shown * ROW
		if canvas > 0 and scroll.CanvasPosition.Y > 0 then
			local real = scroll.AbsoluteCanvasSize.Y
			if real > 0 then
				ratio = math.max(real / canvas, 0.1)
			end
		end
		local need = math.min(#shown, math.ceil(self.height / ROW) + 2)
		local first = math.max(0, math.floor(scroll.CanvasPosition.Y / ratio / ROW))
		for n = 1, math.max(need, #rows) do
			if n <= need and not rows[n] then
				rows[n] = newRow(n)
			end
		end
		-- Cada linha guarda o próprio resto de divisão: ao rolar, só muda a
		-- linha que saiu da tela.
		-- Só some a linha que sobrou. Esconder e mostrar todas a cada atualização
		-- perdia o clique de quem estava com o botão apertado.
		local used: { [Row]: boolean } = {}
		for k = first + 1, math.min(#shown, first + need) do
			local row = rows[(k - 1) % #rows + 1]
			used[row] = true
			if row.parts.field:IsFocused() and row.entry ~= shown[k] then
				row.parts.field:ReleaseFocus()
			end
			bindRow(row, shown[k], (k - 1) * ROW)
		end
		for _, row in rows do
			if not used[row] then
				row.frame.Visible = false
			end
		end
		fillThumbs()
	end
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(self.refreshRows)

	-- ---------------------------------------------------------------- árvore
	local tree = Kit.scroll(page, "Tree")
	tree.BackgroundTransparency = 0
	tree.BackgroundColor3 = C.panel
	tree.ZIndex = 10
	Theme.corner(tree, 10)
	Theme.padding(tree, 6)
	Kit.list(tree, 3)
	type TreeButton = { button: TextButton, node: string?, level: number, parent: string? }
	local treeButtons: { TreeButton } = {}
	local function treeButton(id: string?, level: number, parent: string?, leaf: boolean)
		local b =
			Kit.button(tree, `Node_{id or "all"}`, C.panelLight, if level == 1 then 14 else 13)
		b.LayoutOrder = #treeButtons
		b.Size = UDim2.new(1, -6, 0, if level == 3 then 36 else 40)
		b.TextXAlignment = Enum.TextXAlignment.Left
		b.TextTruncate = Enum.TextTruncate.AtEnd
		b.ZIndex = 11
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 2 + level * 8)
		pad.PaddingRight = UDim.new(0, 6)
		pad.Parent = b
		Kit.press(b, function()
			if id and not leaf then
				-- Tocar de novo na categoria aberta fecha.
				open[id] = not (open[id] and node == id)
			end
			node = id
			if narrow and (leaf or id == nil) then
				tree.Visible = false
			end
			scroll.CanvasPosition = Vector2.zero
			self.refresh()
		end)
		table.insert(treeButtons, { button = b, node = id, level = level, parent = parent })
	end
	treeButton(nil, 1, nil, true)
	for _, sector in SupplyTree.SECTORS do
		treeButton(sector.id, 1, nil, false)
		for _, group in sector.groups do
			local id = `{sector.id}.{group.id}`
			treeButton(id, 2, sector.id, #group.subs < 2)
			if #group.subs > 1 then
				for _, sub in group.subs do
					treeButton(`{id}.{sub}`, 3, id, true)
				end
			end
		end
	end
	Kit.press(drawer, function()
		tree.Visible = not tree.Visible
	end)

	local function refreshTree()
		local count = Supply.index().count
		for _, x in treeButtons do
			local id = x.node
			local n = if id then count[id] or 0 else #Supply.index().list
			local visible = n > 0
			if x.parent and not open[x.parent] then
				visible = false
			end
			local grand = x.parent and string.match(x.parent, "^(.+)%.")
			if grand and not open[grand] then
				visible = false
			end
			x.button.Visible = visible
			if visible then
				local sign = ""
				if id and x.level < 3 then
					sign = if open[id] then "▾ " else "▸ "
				end
				local name = if id then t(`supplycat.{id}`) else t("supply.all")
				x.button.Text = `{sign}{name} ({Supply.int(n)})`
				x.button.BackgroundColor3 = if node == id then C.gold else C.panelLight
			end
		end
	end

	-- ---------------------------------------------------------------- atualização
	function self.select()
		shown =
			SupplyIndex.select(Supply.index(), node, Supply.view, rank, Supply.context(), os.time())
		scroll.CanvasSize = UDim2.fromOffset(0, #shown * ROW)
		empty.Visible = #shown == 0
		empty.Text = t("supply.list.empty")
	end

	function self.refresh()
		if not page.Visible then
			dirty = true
			return
		end
		dirty = false
		search.PlaceholderText = t("supply.search")
		drawer.Text = t("supply.categories")
		local sort = Supply.view.sort
		sortButton.Text = t("supply.sort", { name = t(`supply.sort.{sort or "default"}`) })
		sortButton.BackgroundColor3 = if sort then C.gold else C.panelLight
		for key, b in sortButtons do
			b.Text = t(`supply.sort.{key}`)
			b.BackgroundColor3 = if key == (sort or "default") then C.gold else C.panelLight
		end
		clearButton.Text = t("supply.filter.all")
		-- Sempre no lugar: aparecer e sumir empurrava os filtros sob o mouse.
		clearButton.TextTransparency = if #Supply.view.f == 0 then 0.6 else 0
		for key, b in filterButtons do
			b.Text = t(`supply.filter.{key}`)
			b.BackgroundColor3 = if table.find(Supply.view.f, key) then C.gold else C.panelLight
		end
		headName.Text = t("supply.col.product")
		for id, l in headLabels do
			l.Text = t(`supply.col.{id}`)
		end
		self.refreshCart()
		refreshTree()
		self.select()
		self.refreshRows()
	end

	function self.refreshCart()
		local quote = Supply.quote("pickup")
		cartButton.Text = t("supply.cart.button", {
			n = #Supply.cart(),
			amount = Supply.money(quote.goods),
		})
		cartButton.BackgroundColor3 = if #Supply.cart() > 0 then C.gold else C.panelLight
	end

	-- Largura da página já na escala do painel.
	self.height = 600
	function self.layout(width: number, height: number)
		self.height = height
		narrow = width < NARROW
		drawer.Visible = narrow
		tree.Visible = not narrow
		local left = if narrow then 0 else TREE_W + 10
		search.Position = UDim2.fromOffset(if narrow then 138 else 0, 0)
		search.Size = UDim2.new(1, -(if narrow then 138 else 0) - 258, 0, 44)
		tree.Position = UDim2.fromOffset(0, 92)
		tree.Size = UDim2.new(0, if narrow then 280 else TREE_W, 1, -92)
		body.Position = UDim2.fromOffset(left, 92)
		body.Size = UDim2.new(1, -left, 1, -92)
		if page.Visible then
			self.refreshRows()
		end
	end

	local typed = 0
	search:GetPropertyChangedSignal("Text"):Connect(function()
		typed += 1
		local mine = typed
		task.delay(0.2, function()
			if mine ~= typed then
				return
			end
			local text = search.Text
			rank = if string.match(text, "%S")
				then SupplyIndex.search(Supply.index(), text, Supply.text)
				else nil
			scroll.CanvasPosition = Vector2.zero
			self.refresh()
		end)
	end)
	page:GetPropertyChangedSignal("Visible"):Connect(function()
		if page.Visible and dirty then
			self.refresh()
		end
	end)

	-- Mostra só o que está acabando (botão "produtos com estoque baixo").
	function self.entries(filter: string): { SupplyIndex.Entry }
		return SupplyIndex.select(
			Supply.index(),
			nil,
			{ sort = nil, f = { filter } },
			nil,
			Supply.context(),
			os.time()
		)
	end

	return self
end

return SupplyList
