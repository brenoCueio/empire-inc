--!strict
--[[
	Types: tipos que cruzam a fronteira cliente/servidor.
	O formato completo do perfil salvo fica só no servidor
	(ServerScriptService.Server.Core.ProfileSchema).
]]

export type EstateState = {
	territoryId: string,
	parcels: { string }, -- "px,pz" liberadas
	floors: number,
	premiumFloors: boolean,
	topFloor: number, -- maior índice de andar liberado (0 = térreo)
	nextParcelPrice: number?,
	nextFloorNumber: number?,
	nextFloorPrice: number?,
	itemCount: number,
	maxItems: number,
	passes: { string }, -- Game Passes de território já entregues
}

-- Estado que o servidor envia ao cliente pelo remote StateSync.
export type ClientState = {
	environment: string,
	locale: string,
	personalCash: number,
	diamonds: number,
	devTools: boolean,
	tutorialStep: string,
	-- Território do jogador NESTE servidor (nil até carregar).
	estate: EstateState?,
	-- Últimas movimentações do patrimônio pessoal (mais recentes primeiro).
	recent: { { amount: number, reason: string, at: number } },
	totals: { businessCash: number, revenue: number, expenses: number, profit: number },
	businesses: { [string]: { cash: number, revenue: number, expenses: number } },
	-- Loja (V0.3): depósito, capacidade e pedidos a caminho (ShopService).
	shop: {
		stock: { [string]: number },
		stored: number,
		pendingBoxes: number,
		capacity: number,
		hasDock: boolean,
		pending: { { lot: string, p: string, b: number, eta: number } },
		level: number,
	}?,
}

return nil
