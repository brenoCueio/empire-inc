--!strict
--[[
	CampaignLogic: divulgação da empresa (fila 25), sem Roblox.

	Campanhas pagas por tempo (panfletos, rádio, TV) e sinalização fixa
	(letreiro/totem da marca, outdoor) aumentam a chegada de clientes. O
	efeito soma e tem teto (MAX_BOOST). O pagamento é cobrado no servidor com
	id único pelo número da campanha (shop.campaignSeq) e só depois disso a
	campanha é registrada (commit).

	Salvo em shop.campaigns = { [id] = fim (os.time) }.
]]

local CampaignLogic = {}

export type Campaign = { id: string, cost: number, seconds: number, boost: number, level: number }

CampaignLogic.LIST = table.freeze({
	{ id = "flyers", cost = 300, seconds = 600, boost = 0.2, level = 1 },
	{ id = "radio", cost = 1_500, seconds = 1200, boost = 0.4, level = 3 },
	{ id = "tv", cost = 6_000, seconds = 1800, boost = 0.75, level = 8 },
}) :: { Campaign }

-- Sinalização construída: bônus fixo por item, contado até um limite.
CampaignLogic.SIGNAGE = table.freeze({
	brand_fascia = { boost = 0.04, max = 2 },
	brand_pylon = { boost = 0.03, max = 2 },
	billboard = { boost = 0.08, max = 2 },
})
CampaignLogic.MAX_BOOST = 2 -- chegadas no máximo dobram

function CampaignLogic.get(id: any): Campaign?
	for _, c in CampaignLogic.LIST do
		if c.id == id then
			return c
		end
	end
	return nil
end

function CampaignLogic.canStart(
	shop: any,
	id: any,
	level: number,
	cash: number,
	now: number
): (boolean, string?, number?)
	local c = CampaignLogic.get(id)
	if not c then
		return false, "unknown", nil
	end
	if level < c.level then
		return false, "locked", c.cost
	end
	local ends = shop.campaigns and shop.campaigns[c.id]
	if ends and ends > now then
		return false, "active", c.cost
	end
	if cash < c.cost then
		return false, "no_funds", c.cost
	end
	return true, nil, c.cost
end

-- Registra a campanha (chamar só DEPOIS do pagamento aceito).
function CampaignLogic.commit(shop: any, id: string, now: number)
	local c = CampaignLogic.get(id) :: Campaign
	shop.campaigns = shop.campaigns or {}
	shop.campaigns[id] = now + c.seconds
	shop.campaignSeq = (shop.campaignSeq or 0) + 1
end

-- Tira campanhas vencidas.
function CampaignLogic.prune(shop: any, now: number)
	if not shop.campaigns then
		return
	end
	for id, ends in shop.campaigns do
		if ends <= now then
			shop.campaigns[id] = nil
		end
	end
end

-- Multiplicador de chegadas agora (1 = sem efeito).
function CampaignLogic.boost(shop: any, layout: { [string]: any }, now: number): number
	local total = 0
	for id, ends in shop.campaigns or {} do
		local c = CampaignLogic.get(id)
		if c and ends > now then
			total += c.boost
		end
	end
	local counts: { [string]: number } = {}
	for _, entry in layout do
		local itemId = type(entry) == "table" and entry.i
		local s = type(itemId) == "string" and CampaignLogic.SIGNAGE[itemId]
		if s then
			counts[itemId] = (counts[itemId] or 0) + 1
			if counts[itemId] <= s.max then
				total += s.boost
			end
		end
	end
	return math.min(CampaignLogic.MAX_BOOST, 1 + total)
end

function CampaignLogic.isValid(campaigns: any): boolean
	if type(campaigns) ~= "table" then
		return false
	end
	for id, ends in campaigns do
		if CampaignLogic.get(id) == nil or type(ends) ~= "number" or ends ~= ends or ends < 0 then
			return false
		end
	end
	return true
end

return CampaignLogic
