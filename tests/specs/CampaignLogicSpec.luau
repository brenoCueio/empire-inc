--!strict
local CampaignLogic = require("../../src/shared/Logic/CampaignLogic")

return function(t: any)
	t.describe("CampaignLogic (divulgação)", function()
		t.it("respeita nível, saldo e campanha já ativa", function()
			local shop: any = {}
			t.eq(select(2, CampaignLogic.canStart(shop, "tv", 1, 1e9, 0)), "locked")
			t.eq(select(2, CampaignLogic.canStart(shop, "flyers", 1, 10, 0)), "no_funds")
			t.eq(select(2, CampaignLogic.canStart(shop, "nope", 99, 1e9, 0)), "unknown")
			t.truthy(CampaignLogic.canStart(shop, "flyers", 1, 1e9, 0))
			CampaignLogic.commit(shop, "flyers", 100)
			t.eq(shop.campaigns.flyers, 700)
			t.eq(shop.campaignSeq, 1)
			t.eq(select(2, CampaignLogic.canStart(shop, "flyers", 1, 1e9, 699)), "active")
			t.truthy(CampaignLogic.canStart(shop, "flyers", 1, 1e9, 700))
			CampaignLogic.prune(shop, 700)
			t.eq(shop.campaigns.flyers, nil)
		end)

		t.it("efeito soma campanhas e sinalização, com teto", function()
			local shop: any = { campaigns = { flyers = 1000, radio = 1000 } }
			local layout = {
				a = { i = "brand_fascia" },
				b = { i = "brand_fascia" },
				c = { i = "brand_fascia" },
				d = { i = "shelf" },
			}
			t.truthy(math.abs(CampaignLogic.boost(shop, layout, 0) - 1.68) < 1e-9)
			t.truthy(math.abs(CampaignLogic.boost(shop, layout, 1000) - 1.08) < 1e-9)
			shop.campaigns.tv = 5000
			for n = 1, 4 do
				layout[`bb{n}`] = { i = "billboard" }
			end
			t.eq(CampaignLogic.boost(shop, layout, 0), CampaignLogic.MAX_BOOST)
			t.eq(CampaignLogic.boost({}, {}, 0), 1)
		end)

		t.it("valida o perfil salvo", function()
			t.truthy(CampaignLogic.isValid({ flyers = 10 }))
			t.eq(CampaignLogic.isValid({ hack = 10 }), false)
			t.eq(CampaignLogic.isValid({ flyers = "x" }), false)
		end)
	end)
end
