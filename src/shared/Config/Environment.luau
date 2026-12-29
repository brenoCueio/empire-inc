--!strict
--[[
	Environment: separa DESENVOLVIMENTO, TESTE e PRODUÇÃO (requisito 10).

	Recomendação (ver docs/SETUP_WINDOWS.md): três experiências separadas no
	Roblox, cada uma com o próprio PlaceId. Experiências diferentes já têm
	DataStores totalmente separados. Como segunda barreira, o nome de cada
	DataStore também leva o ambiente como prefixo.

	Regras de segurança:
	- PlaceId desconhecido => "dev" (nunca cai em produção por engano).
	- Dentro do Roblox Studio => nunca "prod", mesmo abrindo o lugar de produção.
	- Ferramentas de teste (DevTools) ficam desligadas em "prod".

	Preencha os PlaceIds depois de criar as experiências.
]]

local Environment = {}

export type Name = "dev" | "test" | "prod"

Environment.PLACE_IDS = table.freeze({
	test = 79122430274799, -- PlaceId da experiência "Empire Inc. [TESTE]"
	prod = 0, -- PlaceId da experiência pública "Empire Inc."
})

function Environment.resolve(placeId: number, isStudio: boolean): Name
	if isStudio then
		return "dev"
	end
	if Environment.PLACE_IDS.prod ~= 0 and placeId == Environment.PLACE_IDS.prod then
		return "prod"
	end
	if Environment.PLACE_IDS.test ~= 0 and placeId == Environment.PLACE_IDS.test then
		return "test"
	end
	return "dev"
end

-- Nome final de um DataStore no ambiente, por exemplo "dev_Profiles_v1".
function Environment.storeName(env: Name, base: string): string
	return `{env}_{base}`
end

function Environment.devToolsAllowed(env: Name): boolean
	return env ~= "prod"
end

-- Quem vê e usa as ferramentas de teste: no Studio, qualquer um; fora dele,
-- só os administradores e só na experiência de TESTE. Um PlaceId
-- desconhecido resolve "dev" e pode ser a produção sem PlaceId preenchido,
-- então lá ninguém usa.
function Environment.devToolsAllowedFor(
	env: Name,
	isStudio: boolean,
	userId: number,
	admins: { [number]: boolean }
): boolean
	if env == "prod" then
		return false
	end
	if isStudio then
		return true
	end
	return env == "test" and admins[userId] == true
end

return Environment
