--!strict
local LostKeys = require("../../src/shared/Logic/LostKeys")

return function(t: any)
	t.describe("LostKeys (letras apertadas junto com o clique)", function()
		t.it("devolve só o começo que o campo não recebeu", function()
			t.eq(LostKeys.missing("vaga", "aga"), "v")
			t.eq(LostKeys.missing("vaga", ""), "vaga")
			t.eq(LostKeys.missing("100", "00"), "1")
			t.eq(LostKeys.missing("vaga", "AGA"), "v")
		end)
		t.it("não mexe no que chegou inteiro nem no que não reconhece", function()
			t.eq(LostKeys.missing("vaga", "vaga"), "")
			t.eq(LostKeys.missing("", ""), "")
			t.eq(LostKeys.missing("cafe", "fé"), "")
			t.eq(LostKeys.missing("ab", "texto colado"), "")
		end)
	end)
end
