--!strict
--[[
	Passes: Game Passes do Empire Tycoon Inc. (ids do Roblox ficam 0 até o dono criar
	os passes no Creator Hub). Benefícios descritos em Strings ("pass.<key>.*")
	e no GDD, seção Monetização comercial. Nenhum depende de sorte.
	Módulo PURO.
]]

export type Pass = { key: string, id: number, price: number }

local Passes: { [string]: Pass } = {
	expansionI = { key = "expansionI", id = 0, price = 499 },
	expansionII = { key = "expansionII", id = 0, price = 499 },
	skyscraper = { key = "skyscraper", id = 0, price = 699 },
}

return Passes
