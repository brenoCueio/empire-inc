--!strict
--[[
	Types: tipos que cruzam a fronteira cliente/servidor.
	O formato completo do perfil salvo fica só no servidor
	(ServerScriptService.Server.Core.ProfileSchema).
]]

-- Estado que o servidor envia ao cliente pelo remote StateSync.
export type ClientState = {
	environment: string,
	locale: string,
	personalCash: number,
	diamonds: number,
	devTools: boolean,
	tutorialStep: string,
	homeSlotId: string?, -- terreno do jogador NESTE servidor
	deedCount: number,
	maxDeeds: number,
	totals: { businessCash: number, revenue: number, expenses: number, profit: number },
	businesses: { [string]: { cash: number, revenue: number, expenses: number } },
}

return nil
