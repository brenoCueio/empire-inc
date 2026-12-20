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
	businesses: { [string]: { cash: number, revenue: number, expenses: number } },
}

return nil
