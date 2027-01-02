--!strict
--[[
	SupplyController: painel do fornecedor (V50).

	Abas: Produtos (lista por categorias, compra por unidade), Carrinho (um
	pedido com vários produtos e três formas de receber), Pedidos e Frota. As
	telas ficam em client/Supply; aqui só a moldura e as ligações. O cliente
	envia o modo e as unidades; preço, espaço e saldo são do servidor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Panel = require(script.Parent.Parent.UI.Panel)
local SupplyCart = require(script.Parent.Parent.Supply.SupplyCart)
local SupplyList = require(script.Parent.Parent.Supply.SupplyList)
local SupplyOrders = require(script.Parent.Parent.Supply.SupplyOrders)
local SupplySheet = require(script.Parent.Parent.Supply.SupplySheet)
local Supply = require(script.Parent.Parent.Supply.SupplyStore)
local BuildController = require(script.Parent.BuildController)
local HudController = require(script.Parent.HudController)
local MapController = require(script.Parent.MapController)
local OrderGuideController = require(script.Parent.OrderGuideController)

local SupplyController = {}

local SIZE = Vector2.new(1240, 720)
local panel: Panel.Panel
local list: any
local cart: any
local orders: any
local sheet: any

local function refreshAll(what: string)
	if not panel or not panel.isOpen() then
		return
	end
	if what == "cart" then
		panel.refresh()
		list.refreshCart()
		if panel.tab == "catalog" then
			list.refreshRows()
		end
	else
		list.refresh()
	end
	cart.refresh()
	sheet.refresh()
	if what == "state" then
		orders.refresh()
	end
end

-- Tamanho útil da página já descontada a escala da tela.
local function layout()
	local scale = panel.gui:FindFirstChildOfClass("UIScale")
	local k = if scale then scale.Scale else 1
	local size = panel.gui.AbsoluteSize
	if size.X <= 0 then
		return
	end
	local w = math.min(SIZE.X, size.X / k * 0.94) - 24
	local h = math.min(SIZE.Y, size.Y / k * 0.94) - 24
	list.layout(w, h - 100)
end

local function markSupplier()
	local loading = Vehicles.LOADING
	MapController.setDestination(
		Supply.t("place.distribution"),
		Vector3.new(loading.x, 0, loading.z)
	)
	panel.close()
end

function SupplyController.toggle()
	if panel then
		if not panel.isOpen() then
			Mode.set("play")
		end
		panel.toggle()
	end
end

-- Aviso do pátio do centro: com pedido pago, mostra o que carregar; sem
-- pedido, abre a lista já no modo "eu busco".
function SupplyController.openPickup()
	if not panel then
		return
	end
	local shop = Supply.shop()
	if shop.orders or shop.pickup then
		Net.fire("CollectPickup")
		panel.open("orders")
	else
		Supply.mode = "pickup"
		panel.open("catalog")
	end
end

function SupplyController.init()
	panel = Panel.new({
		name = "EmpireSupply",
		size = SIZE,
		order = 8,
		title = "supply.title",
		back = "supply.back",
		tabKey = "supply.tab.",
		help = "supplier",
		tabs = {
			{ id = "catalog", icon = "📋" },
			{ id = "cart", icon = "🛒" },
			{ id = "orders", icon = "📦" },
			{ id = "fleet", icon = "🚚" },
		},
		text = function(key: string): string
			local text = Supply.t(key)
			if key == "supply.tab.cart" and #Supply.cart() > 0 then
				return `{text} ({#Supply.cart()})`
			elseif key == "supply.title" then
				return `{text} · {Supply.money(Supply.cash())}`
			end
			return text
		end,
		onOpen = function()
			HudController.setFocus(true)
			Net.fire("RequestSupply")
			layout()
			list.refresh()
		end,
		onHide = function()
			HudController.setFocus(false)
			sheet.close()
		end,
	})
	local function openItem(itemId: string)
		panel.close()
		BuildController.openItem(itemId)
	end
	sheet = SupplySheet.new(panel.frame, openItem)
	list = SupplyList.new(panel.pages.catalog, sheet.open, function()
		panel.open("cart")
	end)
	cart = SupplyCart.new(panel.pages.cart, sheet, list.entries, function()
		panel.open("catalog")
	end)
	orders = SupplyOrders.new(panel.pages.orders, panel.pages.fleet, {
		route = function()
			panel.close()
			OrderGuideController.begin()
		end,
		mark = markSupplier,
		locate = function()
			panel.close()
			OrderGuideController.locateVehicle()
		end,
	})
	panel.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
end

function SupplyController.start()
	HudController.setSupplyToggle(SupplyController.toggle)
	Supply.subscribe(refreshAll)
	Supply.start(function(mode: string)
		-- Retirada: o guia começa sozinho; nos outros, mostra o pedido andando.
		if mode == "pickup" then
			if panel.isOpen() then
				panel.close()
			end
			OrderGuideController.begin()
		elseif panel.isOpen() then
			panel.open("orders")
		end
	end)
	Mode.subscribe(function(mode)
		if mode ~= "play" and panel.isOpen() then
			panel.close()
		end
	end)
end

return SupplyController
