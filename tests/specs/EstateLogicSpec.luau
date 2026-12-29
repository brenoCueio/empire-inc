local Estate = require("../../src/shared/Config/Estate")
local Passes = require("../../src/shared/Config/Passes")
local EstateLogic = require("../../src/shared/Logic/EstateLogic")

return function(t)
	t.describe("EstateLogic (parcelas e andares)", function()
		t.it("território novo: só a parcela do meio da frente (rua) e o térreo", function()
			local e = EstateLogic.new(Estate)
			t.truthy(EstateLogic.owns(e, 2, 0))
			t.falsy(EstateLogic.owns(e, 2, 1))
			t.falsy(EstateLogic.owns(e, 2, 2))
			t.eq(e.floors, 1)
			t.eq(EstateLogic.topFloor(e, Estate), 0)
		end)

		t.it("grade 5×5: 1 grátis, 11 por $, 13 premium (laterais e fundo)", function()
			local tiers = { free = 0, cash = 0, premium = 0 }
			for px = 0, Estate.PARCELS - 1 do
				for pz = 0, Estate.PARCELS - 1 do
					local tier = EstateLogic.tierOf(px, pz, Estate)
					tiers[tier] += 1
				end
			end
			t.eq(tiers.free, 1)
			t.eq(tiers.cash, 11)
			t.eq(tiers.premium, 13)
			-- A frente do meio nunca é premium: a entrada pela rua fica livre.
			for px = 1, 3 do
				t.truthy(EstateLogic.tierOf(px, 0, Estate) ~= "premium", `frente {px}`)
			end
			t.eq(#Estate.CASH_PARCEL_PRICES, tiers.cash)
		end)

		t.it("os dois passes de expansão cobrem as parcelas premium sem repetir", function()
			local seen = {}
			local n = 0
			for key, list in Estate.PREMIUM_PARCEL_PASSES do
				t.truthy(Passes[key], `pass {key} sem configuração`)
				for _, parcel in list do
					local px, pz = string.match(parcel, "^(%d+),(%d+)$")
					t.eq(EstateLogic.tierOf(tonumber(px), tonumber(pz), Estate), "premium", parcel)
					t.falsy(seen[parcel], `parcela repetida {parcel}`)
					seen[parcel] = true
					n += 1
				end
			end
			t.eq(n, 13)
			t.truthy(Passes[Estate.PREMIUM_FLOOR_PASS])
		end)

		t.it("compra de parcela: precisa ser vizinha, por $, e o preço sobe", function()
			local e = EstateLogic.new(Estate)
			local ok, err = EstateLogic.validateBuyParcel(e, 1, 1, 1e9, Estate)
			t.falsy(ok)
			t.eq(err, "not_adjacent") -- diagonal não conta
			ok, err = EstateLogic.validateBuyParcel(e, 0, 0, 1e9, Estate)
			t.eq(err, "premium_only")
			ok, err = EstateLogic.validateBuyParcel(e, 2, 0, 1e9, Estate)
			t.eq(err, "owned")
			local price
			ok, err, price = EstateLogic.validateBuyParcel(e, 2, 1, 100, Estate)
			t.eq(err, "insufficient_funds")
			t.eq(price, Estate.CASH_PARCEL_PRICES[1])
			ok, err, price = EstateLogic.validateBuyParcel(e, 2, 1, price, Estate)
			t.truthy(ok)
			EstateLogic.buyParcel(e, 2, 1)
			t.eq(EstateLogic.nextParcelPrice(e, Estate), Estate.CASH_PARCEL_PRICES[2])
			-- Agora a diagonal (1,1) encosta em (2,1).
			t.truthy((EstateLogic.validateBuyParcel(e, 1, 1, 1e9, Estate)))
		end)

		t.it("recusa parcelas forjadas (fora da grade, fração, texto, NaN)", function()
			local e = EstateLogic.new(Estate)
			for _, bad in
				{ { -1, 2 }, { 5, 2 }, { 2.5, 2 }, { "2", 1 }, { 0 / 0, 1 }, { math.huge, 1 } }
			do
				local ok, err = EstateLogic.validateBuyParcel(e, bad[1], bad[2], 1e9, Estate)
				t.falsy(ok)
				t.eq(err, "bad_parcel")
			end
		end)

		t.it("dá para comprar as 11 parcelas por $ e depois acabam", function()
			local e = EstateLogic.new(Estate)
			local bought = 0
			for _ = 1, 20 do
				for px = 1, 3 do
					for pz = 0, 3 do
						if EstateLogic.validateBuyParcel(e, px, pz, 1e12, Estate) then
							EstateLogic.buyParcel(e, px, pz)
							bought += 1
						end
					end
				end
			end
			t.eq(bought, 11)
			t.eq(EstateLogic.nextParcelPrice(e, Estate), nil)
			t.eq(EstateLogic.parcelState(e, 1, 1, Estate), "owned")
			t.eq(EstateLogic.parcelState(e, 0, 0, Estate), "premium")
		end)

		t.it("estados visuais: sua, à venda, bloqueada, premium", function()
			local e = EstateLogic.new(Estate)
			t.eq(EstateLogic.parcelState(e, 2, 0, Estate), "owned")
			t.eq(EstateLogic.parcelState(e, 2, 1, Estate), "available")
			t.eq(EstateLogic.parcelState(e, 1, 0, Estate), "available")
			t.eq(EstateLogic.parcelState(e, 1, 1, Estate), "blocked")
			t.eq(EstateLogic.parcelState(e, 4, 4, Estate), "premium")
		end)

		t.it("Game Pass de expansão entrega 8 parcelas e não duplica", function()
			local e = EstateLogic.new(Estate)
			t.eq(EstateLogic.grantPremiumParcels(e, "expansionI", Estate), 8)
			t.eq(EstateLogic.grantPremiumParcels(e, "expansionI", Estate), 0)
			t.truthy(e.passes.expansionI)
			t.truthy(EstateLogic.owns(e, 0, 0))
			t.eq(EstateLogic.grantPremiumParcels(e, "inexistente", Estate), 0)
			t.eq(e.cashBought, 0) -- premium não gasta as parcelas por $
		end)

		t.it("andares: 2 a 7 em ordem por $, 8 a 10 só com o pass", function()
			local e = EstateLogic.new(Estate)
			t.falsy(EstateLogic.floorAllowed(e, 1, Estate))
			for n = 2, 7 do
				local ok, err, price, number = EstateLogic.validateBuyFloor(e, 1e12, Estate)
				t.truthy(ok, tostring(err))
				t.eq(number, n)
				t.eq(price, Estate.FLOOR_PRICES[n])
				EstateLogic.buyFloor(e)
			end
			local ok, err, _, number = EstateLogic.validateBuyFloor(e, 1e12, Estate)
			t.falsy(ok)
			t.eq(err, "premium_only")
			t.eq(number, 8)
			t.eq(EstateLogic.topFloor(e, Estate), 6)
			t.falsy(EstateLogic.floorAllowed(e, 7, Estate))
			EstateLogic.grantPremiumFloors(e)
			t.truthy(EstateLogic.floorAllowed(e, 9, Estate))
			t.eq(EstateLogic.topFloor(e, Estate), 9)
			t.falsy(EstateLogic.floorAllowed(e, 10, Estate))
			t.falsy(EstateLogic.floorAllowed(e, -1, Estate))
			t.falsy(EstateLogic.floorAllowed(e, 1.5, Estate))
		end)

		t.it("andar sem saldo devolve o preço para a mensagem", function()
			local e = EstateLogic.new(Estate)
			local ok, err, price = EstateLogic.validateBuyFloor(e, 10, Estate)
			t.falsy(ok)
			t.eq(err, "insufficient_funds")
			t.eq(price, Estate.FLOOR_PRICES[2])
		end)

		t.it("área das parcelas e andares em uso", function()
			local e = EstateLogic.new(Estate)
			local side, total = EstateLogic.area(8, Estate)
			t.eq(side, 80)
			t.eq(total, 51200)
			t.eq(EstateLogic.floorCount(e, Estate), 1)
		end)
		t.it("célula -> parcela (80 studs = 20 células)", function()
			local px, pz = EstateLogic.parcelOfCell(0, 99, Estate)
			t.eq(px, 0)
			t.eq(pz, 4)
			px, pz = EstateLogic.parcelOfCell(40, 59, Estate)
			t.eq(px, 2)
			t.eq(pz, 2)
		end)
	end)
end
