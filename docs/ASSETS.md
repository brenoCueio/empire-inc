# Biblioteca de assets do Empire Tycoon Inc.

Como usamos modelos prontos (Toolbox / Creator Store) com segurança, e como
nada feito no Studio se perde ao trocar de computador ou reconstruir pelo Rojo.

## 1. Regras

1. **Procure antes de modelar.** Para árvores, arbustos, pedras, postes,
   casas, carros e móveis, procure primeiro na Toolbox / Creator Store.
2. **Só gratuitos e com uso permitido em experiências.** Anote o id, o autor e
   o link. Prefira criadores verificados e modelos com muitas avaliações.
3. **Nenhum script dentro do asset.** Todo script é removido na auditoria. O
   teste `tests/specs/AssetsSpec.luau` falha se algum `.rbxm` tiver script, e o
   `AssetLibrary` remove de novo qualquer script que escape.
4. **Sistemas críticos são sempre código nosso**: economia, compras com Robux,
   salvamento, segurança e posse de terrenos. Assets externos são só visual.
5. **Registro obrigatório.** Todo arquivo em `assets/` tem uma entrada em
   `src/shared/Config/Assets.luau` (origem, licença, revisor, data). O teste
   falha se faltar.
6. **Identidade visual.** Depois de importar, ajuste cores e materiais para a
   paleta do jogo (estilizado, moderno, cores limpas).
7. **Sempre há plano B.** Se o arquivo não existir, o jogo usa o modelo
   procedural (formas simples), então nada quebra.

## 2. Onde os assets ficam

```
assets/
  Nature/      árvores, arbustos, pedras
  Props/       postes, bancos, placas, lixeiras
  Buildings/   casas e fachadas decorativas
  Vehicles/    carros (decorativos na V0.2; dirigíveis na logística)
  Furniture/   móveis de loja (prateleira, balcão, geladeira)
```

O Rojo coloca essa pasta em `ReplicatedStorage.AssetLibrary`. Cada arquivo
`assets/<Categoria>/<Nome>.rbxm` vira `AssetLibrary.<Categoria>.<Nome>`.

Chaves que o código já usa (`Assets.SLOTS`): `nature.tree`,
`nature.treeAlt`, `nature.bush`, `nature.rock`, `props.streetLamp`,
`props.bench`, `buildings.houseA/B/C`, `vehicles.carA/B/C`,
`furniture.shelf/counter/fridge`. Hoje a cidade já troca as árvores
procedurais por `nature.tree` / `nature.treeAlt` quando eles existem.

## 3. Importar e auditar no Studio (passo a passo)

1. Abra o place de desenvolvimento com o Rojo conectado (`scripts\dev.ps1`).
2. Na Toolbox, escolha os modelos e anote os ids (botão direito → *Copy Asset ID*).
3. Abra **View → Command Bar**, cole o script abaixo, troque a lista `IDS` e
   aperte Enter.
4. O script carrega cada modelo numa pasta `ServerStorage.AssetInbox`, remove
   todos os scripts, ancora as peças e imprime um relatório (autor, peças,
   scripts removidos). Nada vai para o Workspace.
5. Revise cada modelo na pasta. Ajuste cores e materiais. Renomeie para o nome
   final (ex.: `Tree`).
6. Clique com o botão direito no modelo → **Save to File...** e salve em
   `assets/<Categoria>/<Nome>.rbxm` dentro da pasta do repositório.
7. Adicione a entrada em `src/shared/Config/Assets.luau` com os dados do
   relatório e rode `lune run tests/run`.
8. Faça commit (`git add assets src/shared/Config/Assets.luau`). No outro PC,
   `git pull` traz o arquivo e o Rojo coloca no jogo.

```lua
-- Empire Tycoon Inc. – importação auditada de assets (Command Bar do Studio)
local IDS = {
	-- [id] = "Categoria/Nome",  ex.: [1234567890] = "Nature/Tree",
}

local InsertService = game:GetService("InsertService")
local MarketplaceService = game:GetService("MarketplaceService")
local ServerStorage = game:GetService("ServerStorage")

local inbox = ServerStorage:FindFirstChild("AssetInbox") or Instance.new("Folder")
inbox.Name = "AssetInbox"
inbox.Parent = ServerStorage

for id, target in IDS do
	local ok, container = pcall(InsertService.LoadAsset, InsertService, id)
	if not ok then
		warn(("[Assets] %d: não carregou (%s)"):format(id, tostring(container)))
		continue
	end
	local info = select(2, pcall(MarketplaceService.GetProductInfo, MarketplaceService, id)) or {}
	local removed, parts = {}, 0
	for _, d in container:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			table.insert(removed, d:GetFullName() .. " (" .. d.ClassName .. ")")
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = true
			parts += 1
		end
	end
	local model = container:GetChildren()[1]
	if model then
		model.Name = string.match(target, "[^/]+$") or model.Name
		model:SetAttribute("SourceAssetId", id)
		model:SetAttribute("SourceCreator", info.Creator and info.Creator.Name or "?")
		model:SetAttribute("Target", target)
		model.Parent = inbox
	end
	container:Destroy()
	print(("[Assets] %d -> %s | autor: %s | peças: %d | scripts removidos: %d"):format(
		id, target, info.Creator and info.Creator.Name or "?", parts, #removed))
	for _, r in removed do
		print("           removido: " .. r)
	end
end
print("[Assets] Pronto. Revise ServerStorage.AssetInbox e salve com Save to File.")
```

Plugins não fazem parte da biblioteca: só instale plugins de criadores
conhecidos e nunca use plugin para gerar código de sistemas críticos.

## 4. Nada se perde entre PCs (Studio ↔ repositório)

O repositório é a fonte da verdade. O Rojo só **envia** para o Studio. O que
for feito direto no Studio precisa voltar para o repositório:

| O que mudou no Studio | Como preservar |
| --- | --- |
| Modelo importado ou ajustado | *Save to File* em `assets/<Categoria>/` + registro em `Assets.luau` |
| Script editado no Studio | Não edite scripts no Studio: edite em `src/` (o Rojo sincroniza) |
| Mapa (ruas, prédios, territórios) | É código (`Config/City.luau` + `CityBuilder`). Mudou a planta? Mude o código |
| Terreno (montanhas) | É gerado por `TerrainBuilder` a partir de `City.luau` |
| Propriedades de serviços (Lighting, Workspace) | `default.project.json` (`$properties`) ou `WorldService` |

Opção avançada: `rojo syncback` (Rojo 7.5+) copia instâncias do place para
arquivos. Use só para a pasta `assets/` e confira o `git diff` antes do commit.

## 5. Primeiro pacote sugerido

Árvores (2), arbusto, pedra, poste de rua, banco de praça, 3 casas, 3 carros,
prateleira, balcão e geladeira expositora. Critérios: estilo limpo e
colorido, poucas peças (árvore < 30 peças, casa < 300), sem scripts, sem
logotipos de marcas reais.

## 6. Sons candidatos (busca de 29/12/2026, pela Loja do Criador)

Todos são gratuitos e aparecem como "Obtenha" na loja. Os da Pro Sound Effects são licenciados
pelo Roblox para uso em qualquer experiência. **Ainda não foram ouvidos** (a busca foi feita pelo
site, sem áudio), então ficam pendentes até alguém ouvir no Studio. Só depois trocar o `id` em
`src/shared/Config/Sounds.luau`.

| Chave | ID | Nome na loja | Autor | Licença | Duração | Situação |
| --- | --- | --- | --- | --- | --- | --- |
| `espresso` | 9119625937 | Steam Screech Espresso Machine 2 (SFX) | Pro Sound Effects | Gratuito, licença Roblox | 10 s | Pendente de audição |
| `ambStore` | 9112820612 | Las Vegas Shopping Mall 1 (SFX), multidão distante e passos, laço | Pro Sound Effects | Gratuito, licença Roblox | 36 s | Pendente de audição |
| `notify` | 9113866991 | Computer Beeps And Tones Synth Hits Bright 1 (SFX) | Pro Sound Effects | Gratuito, licença Roblox | 0,6 s | Pendente de audição |

Alternativas:
- `ambStore`: 9112821242 (mais vozes perto) e 9112744423 (ambiente de banco).
- `notify`: 9113867372 e 9125447056 (sons de vidro, 2 s).

### Sons novos da seção 5a do ROTEIRO_ASSETS (mesma busca, mesmas regras)

| Chave | ID | Nome na loja | Autor | Licença | Duração | Situação |
| --- | --- | --- | --- | --- | --- | --- |
| `water` | 9120557306 | Water Fountain 1 (SFX), chafariz de perto, respingos | Pro Sound Effects | Gratuito, licença Roblox | 36 s | Pendente de audição |
| `creak` | 9118714001 | Rope Creaks Handling Various Creaks 1 (SFX) | Pro Sound Effects | Gratuito, licença Roblox | 13 s | Pendente de audição |
| `scoop` | 9125610697 | Ice Cream Scooping Out Of Container Metal Scoop (SFX) | Pro Sound Effects | Gratuito, licença Roblox | 2 s | Pendente de audição |
| `ambEvent` | 9112820612 | Las Vegas Shopping Mall 1 (SFX), o mesmo de `ambStore` | Pro Sound Effects | Gratuito, licença Roblox | 36 s | Pendente de audição |

Alternativas:
- `ambEvent`: a busca de 29/12/2026 não achou som de feira ou festival da Pro Sound Effects; 9114014598 (Crowd Small Audience 15) é a opção seguinte.
- `water`: 9120557629 (fonte interna, com vozes ao fundo).
- `creak`: 9120830761 (Wood Creak Constant Creaks 1, 1,5 s, curto para repetir) e 9120829478.
- `scoop`: o pedido era de até 1 s, e o mais curto encontrado tem 2 s. Dá para usar o começo dele
  ou testar 9125610944 (3 s).
