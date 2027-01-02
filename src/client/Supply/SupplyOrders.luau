--!strict
--[[
	SupplyOrders: abas Pedidos (o que está a caminho ou esperando retirada,
	com as ações da retirada) e Frota (veículos, rotas de motorista e
	contratos). Um cartão por pedido, com número, progresso e próxima ação.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local OrderLogic = require(ReplicatedStorage.Shared.Logic.OrderLogic)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)
local Kit = require(script.Parent.SupplyKit)
local Supply = require(script.Parent.SupplyStore)

local SupplyOrders = {}

local t = Supply.t
local C = Theme.colors

export type Actions = {
	route: () -> (), -- inicia a rota passo a passo
	mark: () -> (), -- marca o fornecedor no mapa
	locate: () -> (), -- aponta o veículo
}

local function card(parent: Instance, order: number): Frame
	local f = Kit.frame(parent, `Card{order}`, C.panel)
	f.LayoutOrder = order
	f.Size = UDim2.new(1, -8, 0, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	Theme.corner(f, 10)
	Theme.padding(f, 10)
	Kit.list(f, 4)
	return f
end

local function row(parent: Instance, order: number, text: string, color: Color3?, bold: boolean?)
	local l = Kit.paragraph(parent, `Text{order}`, 14, bold, color)
	l.LayoutOrder = order
	l.Text = text
	return l
end

local function buttons(parent: Instance, order: number): Frame
	local f = Kit.frame(parent, "Buttons")
	f.LayoutOrder = order
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.25, -6, 0, 44)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = f
	return f
end

local function action(parent: Instance, order: number, text: string, color: Color3, act: () -> ())
	local b = Kit.button(parent, `Action{order}`, color, 14)
	b.LayoutOrder = order
	b.Text = text
	b.TextWrapped = true
	b.Activated:Connect(act)
end

local function nameOf(id: string): string
	local e = Supply.index().byId[id]
	return if e then e.name else id
end

local function contents(units: { [string]: number }): string
	local ids = {}
	for id in units do
		table.insert(ids, id)
	end
	table.sort(ids)
	local out = {}
	for n, id in ids do
		if n > 4 then
			table.insert(out, t("supply.order.more", { n = #ids - 4 }))
			break
		end
		table.insert(out, `{Supply.int(units[id])}× {nameOf(id)}`)
	end
	return table.concat(out, ", ")
end

function SupplyOrders.new(page: Frame, fleetPage: Frame, actions: Actions)
	local self = {}
	local scroll = Kit.scroll(page, "Orders")
	scroll.Size = UDim2.fromScale(1, 1)
	Kit.list(scroll, 8)
	local fleet = Kit.scroll(fleetPage, "Fleet")
	fleet.Size = UDim2.fromScale(1, 1)
	Kit.list(fleet, 8)
	local bars: { { eta: number, total: number, bar: Frame, text: TextLabel } } = {}

	local function clearAll(holder: Instance)
		for _, c in holder:GetChildren() do
			if c:IsA("GuiObject") then
				c:Destroy()
			end
		end
	end

	local function progress(parent: Instance, order: number, eta: number, total: number)
		local text = row(parent, order, "", C.gold, true)
		local back = Kit.frame(parent, "Bar", C.background)
		back.LayoutOrder = order + 1
		back.Size = UDim2.new(1, 0, 0, 10)
		Theme.corner(back, 5)
		local bar = Kit.frame(back, "Fill", C.gold)
		Theme.corner(bar, 5)
		table.insert(bars, { eta = eta, total = math.max(total, eta, 1), bar = bar, text = text })
	end

	local function tick()
		local elapsed = os.clock() - Supply.syncedAt
		for _, b in bars do
			local left = math.max(0, b.eta - elapsed)
			b.bar.Size = UDim2.fromScale(math.clamp(1 - left / b.total, 0, 1), 1)
			b.text.Text = if left > 0
				then t("supply.order.eta", { time = Supply.clock(left) })
				else t("supply.order.unloading")
		end
	end

	local function renderOrders()
		clearAll(scroll)
		table.clear(bars)
		local shop, vehicle = Supply.shop(), Supply.vehicle()
		local n = 0
		-- Espaço do depósito: responde "cabe mais?" sem abrir o carrinho.
		n += 1
		local space = card(scroll, n)
		row(
			space,
			1,
			t("supply.storage", {
				stored = shop.stored or 0,
				capacity = shop.capacity or 0,
				pending = shop.pendingBoxes or 0,
			})
		)
		local waiting = shop.orders or {}
		local old = shop.pickup
		if #waiting > 0 or old or (vehicle.boxes or 0) > 0 then
			n += 1
			local f = card(scroll, n)
			row(f, 1, t("supply.pickup.title"), C.gold, true)
			if old then
				row(
					f,
					2,
					t(`supply.pickupState.{old.state or "paid"}`, {
						name = nameOf(old.p),
						got = old.got,
						n = old.n,
					})
				)
			end
			for k, order in waiting do
				local boxes, units = StockLogic.orderLeft(order)
				local left: { [string]: number } = {}
				for _, line in order.l do
					if line.u > line.g then
						left[line.p] = line.u - line.g
					end
				end
				row(
					f,
					2 + k,
					`{t("supply.pickup.line", {
						n = OrderLogic.code(order.o),
						boxes = boxes,
						units = Supply.int(units),
					})}\n{contents(left)}`
				)
			end
			row(
				f,
				20,
				t("supply.cargo", {
					boxes = vehicle.boxes or 0,
					capacity = vehicle.capacity or 0,
				}),
				C.textMuted
			)
			local b = buttons(f, 21)
			action(b, 1, t("supply.act.route"), C.action, actions.route)
			action(b, 2, t("supply.callPickup"), C.actionDark, function()
				Net.fire("CallVehicle")
			end)
			if vehicle.spawned then
				action(b, 3, t("supply.act.locate"), C.panelLight, actions.locate)
			end
			action(b, 4, t("supply.navigate"), C.panelLight, actions.mark)
			if vehicle.nearDC and (#waiting > 0 or old) then
				action(b, 5, t("supply.act.load"), C.gold, function()
					Net.fire("CollectPickup")
				end)
			end
			if vehicle.nearDock and (vehicle.boxes or 0) > 0 then
				action(b, 6, t("supply.unload"), C.gold, function()
					Net.fire("UnloadCargo")
				end)
			end
		end
		-- A caminho: agrupado por pedido e por chegada (viagens do motorista).
		type Group = {
			key: string,
			order: number?,
			eta: number,
			total: number,
			boxes: number,
			units: { [string]: number },
			vehicle: string?,
		}
		local groups: { [string]: Group } = {}
		local list: { Group } = {}
		for _, d in shop.pending or {} do
			local key = if d.o then `{d.o}_{d.eta}` else d.lot
			local g = groups[key]
			if not g then
				g = {
					key = key,
					order = d.o,
					eta = d.eta,
					total = d.s or d.eta,
					boxes = 0,
					units = {},
					vehicle = d.d,
				}
				groups[key] = g
				table.insert(list, g)
			end
			g.boxes += d.b
			local e = Supply.index().byId[d.p]
			g.units[d.p] = (g.units[d.p] or 0)
				+ (d.u or d.b * (if e then e.product.unitsPerBox else 0))
		end
		for _, g in list do
			n += 1
			local f = card(scroll, n)
			local title = if g.order
				then t("supply.order.title", { n = OrderLogic.code(g.order) })
				else t("supply.order.auto")
			local who = if g.vehicle
				then t("supply.order.driver", { vehicle = t(`vehicle.{g.vehicle}`) })
				else t("supply.order.supplier")
			row(f, 1, `{title} · {who}`, C.gold, true)
			row(f, 2, `{t("supply.order.boxes", { n = g.boxes })} {contents(g.units)}`)
			progress(f, 3, g.eta, g.total)
		end
		if n == 1 then
			n += 1
			row(card(scroll, n), 1, t("supply.order.none"), C.textMuted)
		end
		tick()
	end

	local function renderFleet()
		clearAll(fleet)
		local shop, vehicle = Supply.shop(), Supply.vehicle()
		local busy: { [string]: boolean } = {}
		for _, d in shop.pending or {} do
			if d.d then
				busy[d.d] = true
			end
		end
		for n, v in Vehicles.FLEET do
			local f = card(fleet, n)
			local owned = vehicle.owned and vehicle.owned[v.id]
			local active = owned and vehicle.active == v.id
			row(
				f,
				1,
				`{t(`vehicle.{v.id}`)} · {t("supply.fleet.capacity", { n = v.capacity })}`,
				C.gold,
				true
			)
			local driver = shop.drivers and shop.drivers[v.id]
			local status = if not owned
				then t("supply.fleet.price", {
					amount = Supply.money(v.price or 0),
					level = v.unlockLevel or 1,
				})
				elseif driver then t("supply.fleet.route", { name = nameOf(driver.p) })
				elseif busy[v.id] then t("supply.fleet.trip")
				elseif active then t("supply.fleet.active")
				else t("supply.fleet.idle")
			row(f, 2, status, C.textMuted)
			local b = buttons(f, 3)
			if not owned then
				action(b, 1, t("supply.fleet.buy"), C.action, function()
					Net.fire("BuyVehicle", v.id)
				end)
			elseif driver then
				action(b, 1, t("supply.fleet.stop"), C.panelLight, function()
					Net.fire("SetDriver", driver.p, false)
				end)
			elseif active then
				action(b, 1, t("supply.callPickup"), C.action, function()
					Net.fire("CallVehicle")
				end)
			elseif not busy[v.id] then
				action(b, 1, t("supply.fleet.use"), C.action, function()
					Net.fire("SelectVehicle", v.id)
				end)
			end
			if not b:FindFirstChildOfClass("TextButton") then
				b.Visible = false
			end
		end
		local f = card(fleet, 20)
		row(f, 1, t("supply.contracts.title"), C.gold, true)
		local any = false
		local k = 2
		for id, c in shop.contracts or {} do
			any = true
			row(
				f,
				k,
				t("supply.contracts.line", {
					name = nameOf(id),
					boxes = c.b,
					min = c.every // 60,
				})
			)
			local b = buttons(f, k + 1)
			action(b, 1, t("supply.contracts.cancel"), C.panelLight, function()
				Net.fire("SetContract", id, 0, 600)
			end)
			k += 2
		end
		if not any then
			row(f, 2, t("supply.contracts.none"), C.textMuted)
		end
	end

	function self.refresh()
		if page.Visible then
			renderOrders()
		elseif fleetPage.Visible then
			renderFleet()
		end
	end
	page:GetPropertyChangedSignal("Visible"):Connect(self.refresh)
	fleetPage:GetPropertyChangedSignal("Visible"):Connect(self.refresh)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if page.Visible then
				tick()
			end
		end
	end)
	return self
end

return SupplyOrders
