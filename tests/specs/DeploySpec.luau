local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Environment = require("../../src/shared/Config/Environment")

return function(t)
	t.describe("Deploy (ambientes)", function()
		local places = serde.decode("json", fs.readFile("deploy/places.json"))

		t.it("deploy/places.json e Environment.luau têm os mesmos PlaceIds", function()
			t.eq(places.test.placeId, Environment.PLACE_IDS.test, "test")
			t.eq(places.prod.placeId, Environment.PLACE_IDS.prod, "prod")
		end)

		t.it("teste e produção nunca são o mesmo lugar", function()
			if places.test.placeId ~= 0 then
				t.truthy(places.test.placeId ~= places.prod.placeId)
			end
		end)

		t.it("lugar de teste resolve como 'test' e nunca como 'prod'", function()
			if places.test.placeId ~= 0 then
				t.eq(Environment.resolve(places.test.placeId, false), "test")
			end
		end)
	end)
end
