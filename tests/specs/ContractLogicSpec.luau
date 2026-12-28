--!strict
local Products = require("../../src/shared/Config/Products")
local ContractLogic = require("../../src/shared/Logic/ContractLogic")

return function(t)
	t.describe("ContractLogic (fornecimento recorrente)", function()
		t.it("valida produto, caixas e intervalo", function()
			local shop: any = {}
			t.truthy(ContractLogic.set(shop, "pasta", 2, 600, 0, Products))
			t.eq(
				select(2, ContractLogic.set(shop, "acai_500", 1, 600, 0, Products)),
				"unknown_product"
			)
			t.eq(
				select(2, ContractLogic.set(shop, "kit_gift", 1, 600, 0, Products)),
				"unknown_product"
			)
			t.eq(select(2, ContractLogic.set(shop, "pasta", 0, 600, 0, Products)), "invalid_boxes")
			t.eq(select(2, ContractLogic.set(shop, "pasta", 1, 5, 0, Products)), "invalid_every")
			t.truthy(ContractLogic.isValid(shop.contracts))
		end)

		t.it("um pedido por ciclo; ciclos perdidos não acumulam", function()
			local shop: any = {}
			ContractLogic.set(shop, "pasta", 2, 600, 100, Products)
			t.eq(table.concat(ContractLogic.due(shop, 100), ","), "pasta")
			ContractLogic.advance(shop, "pasta", true, 100)
			t.eq(#ContractLogic.due(shop, 699), 0)
			-- Jogador fora por 1 hora: só um pedido ao voltar.
			t.eq(#ContractLogic.due(shop, 4000), 1)
			ContractLogic.advance(shop, "pasta", true, 4000)
			t.eq(#ContractLogic.due(shop, 4001), 0)
		end)

		t.it("três falhas seguidas suspendem; sucesso zera a contagem", function()
			local shop: any = {}
			ContractLogic.set(shop, "pasta", 2, 600, 0, Products)
			ContractLogic.advance(shop, "pasta", false, 0)
			ContractLogic.advance(shop, "pasta", true, 600)
			t.eq(shop.contracts.pasta.fails, 0)
			ContractLogic.advance(shop, "pasta", false, 1200)
			ContractLogic.advance(shop, "pasta", false, 1800)
			t.eq(ContractLogic.advance(shop, "pasta", false, 2400), "paused")
			t.eq(shop.contracts.pasta, nil)
		end)

		t.it("limite de contratos", function()
			local shop: any = {}
			local n = 0
			for _, p in Products.LIST do
				if n < ContractLogic.MAX then
					t.truthy(ContractLogic.set(shop, p.id, 1, 600, 0, Products))
					n += 1
				end
			end
			t.eq(
				select(2, ContractLogic.set(shop, "pasta_x_none", 1, 600, 0, Products)),
				"unknown_product"
			)
			local extra
			for _, p in Products.LIST do
				if not shop.contracts[p.id] then
					extra = p.id
					break
				end
			end
			t.eq(select(2, ContractLogic.set(shop, extra, 1, 600, 0, Products)), "too_many")
		end)
	end)
end
