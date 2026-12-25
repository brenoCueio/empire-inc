# Continuidade — como assumir o projeto

Leia isto primeiro se você é uma IA (ou pessoa) assumindo o Empire Tycoon Inc. sem
contexto. Depois leia, nesta ordem: [AGENTS.md](../AGENTS.md) (regras),
[STATUS.md](../STATUS.md) (onde estamos), [KNOWN_ISSUES.md](KNOWN_ISSUES.md)
(problemas abertos), [V0.3_PLAN.md](V0.3_PLAN.md) (próximo trabalho) e o
[GDD.md](../GDD.md) só nas seções que a tarefa tocar.

Atualizado em 2026-12-21 (V0.3b picape).

## Estado em uma frase

**Em andamento: V0.3.** Feito e testado automaticamente (aguardando QA no
Studio): V0.3a (fornecedor, depósito), V0.3c (expositores e reposição), V0.3d
(clientes NPC, fila, caixa, vendas) e parte da V0.3e (painel, preços, nível).
Também feitos: missões de introdução (perfil v8) e V0.3b picape (perfil v9,
`VehicleService`/`VehicleController`, carga em `StockLogic` "picape").
Falta: simulador econômico e multiplicadores.

V0.2 (cidade, território por parcelas, construção, expansão, mapa, HUD,
persistência) passou no QA manual do Studio (docs/qa/r2-176f4e2: 12 OK e 2 OK
com ressalva; ressalvas corrigidas no commit 359fe98) e está sendo publicada na
experiência privada **Empire Inc. [TESTE]** para o dono jogar no PC e no
celular. Próxima versão: **V0.3, primeira operação comercial**.

## Checkpoints estáveis

| Ref | O que é |
| --- | --- |
| branch `checkpoint/v0.2` (bb40a49) | V0.2 original, antes da revisão (reprovada no Studio) |
| branch `checkpoint/v0.2-final` | V0.2 revisada, aprovada no QA, base da V0.3 |
| `main` | sempre verde no CI; trabalhe em branch e faça merge pequeno |

O proxy do ambiente de nuvem recusa push de tags; por isso os checkpoints são
branches. Nunca reescreva o histórico dessas branches.

## Pessoas e regras do dono (resumo; a lista completa está no AGENTS.md)

- Dono: Breno (escreve em português). Público do jogo: PT-BR e EN.
- **Nunca publicar na experiência pública** nem ligar monetização real sem
  autorização escrita. TESTE é privada e só recebe versões aprovadas.
- **Nada é "pronto" só porque o código existe.** Toda versão passa por QA
  manual no Studio com prints, salvo em `docs/qa/<rodada>/RELATORIO.md`.
- Pedir ao dono só autenticação, autorização, decisão importante ou teste no
  Roblox. Fora isso, decidir e seguir.
- Monetização forte é permitida (multiplicadores, $, VIP), mas transparente,
  com teto e sem pressão enganosa (GDD, Monetização comercial).
- Assets externos só auditados, sem scripts, registrados (docs/ASSETS.md).
  Economia, compras, salvamento, segurança e terrenos: só código próprio.
- Dois PCs Windows; arquivos grandes no HD externo "Roblox Servidor"; nada de
  caminhos absolutos ou letras de unidade fixas no repositório.

## Ambiente e ferramentas

| Ferramenta | Versão | Uso |
| --- | --- | --- |
| Rojo | 7.8.1 | `rojo serve` (Studio) e `rojo build` |
| Lune | 0.11.2 | testes (`lune run tests/run`) e fumaça do servidor |
| StyLua / Selene | rokit.toml | formatação e lint |
| luau-lsp (opcional) | compilado | `luau-lsp analyze` para checar APIs do cliente |

- Verificação completa: `bash scripts/check.sh` (Linux) ou `scripts\check.ps1`
  (Windows). Roda StyLua, Selene, 139 testes de unidade, `rojo build` e a
  fumaça de integração (2 servidores simulados, 96 verificações).
- Setup no Windows: [SETUP_WINDOWS.md](SETUP_WINDOWS.md).
- Checagem de tipos do cliente (opcional): `rojo sourcemap default.project.json
  -o sourcemap.json` e `luau-lsp analyze --sourcemap=sourcemap.json
  --definitions=<globalTypes.d.luau> --platform=roblox src`. Os avisos
  restantes são falsos positivos conhecidos (narrowing de upvalue, "could be
  nil", indexadores de Strings); erro de nome de API aparece de verdade.

## Ambientes

| Ambiente | Onde | DataStore | Ferramentas de teste |
| --- | --- | --- | --- |
| DEV | Roblox Studio, lugar "Empire Inc. [DEV]" | prefixo `dev_` | sim (botão 🧪) |
| TESTE | experiência privada "Empire Inc. [TESTE]" | prefixo `test_` | sim (botão 🧪) |
| PRODUÇÃO | ainda não existe | `prod_` | nunca |

`Config/Environment.luau` decide pelo PlaceId (desconhecido ⇒ dev; Studio ⇒
dev). `deploy/places.json` e `Environment.PLACE_IDS` precisam bater (há teste).
Publicar em TESTE: [SETUP_WINDOWS.md](SETUP_WINDOWS.md), seção 4.1.

## Mapa do código

| Assunto | Arquivos |
| --- | --- |
| Inicialização e ordem dos serviços | `src/server/Main.server.luau`, `src/client/Main.client.luau` |
| Dinheiro (único caminho) | `Services/EconomyService` → `Core/Ledger` (contas `personal` e `business:<id>`) |
| Perfil e migrações (v4) | `Core/ProfileSchema`, `Core/ProfileSession` (trava de sessão, backup), `Services/DataService` |
| Compras com Robux | `Core/ReceiptProcessor` (livro permanente), `Services/MonetizationService`, `Config/Passes` |
| Cidade | `Config/City` (planta: ruas, bairros, territórios, marcos), `Core/CityBuilder`, `Core/TerrainBuilder` |
| Território e parcelas | `Config/Estate` (TIER_MAP, preços, passes), `Logic/EstateLogic`, `Services/EstateService`, cliente `Controllers/ExpandController` |
| Construção | `Config/Catalog` (37 itens), `Config/Build`, `Logic/BuildLogic` (validação, camadas floor/object/edge, suportes), `Services/BuildService`, `Build/ItemModel` (geometria), `Build/AssetLibrary` |
| Escala | `Config/Dimensions` + [DIMENSIONS.md](DIMENSIONS.md) (personagem como régua) |
| Interface | `Controllers/HudController`, `BuildController`, `MapController`, `TutorialController`, `UI/Theme`, `UI/BuildCamera` |
| Textos | `Localization/Strings` (pt-br e en, sempre os dois) |
| Remotes | `Net/Remotes` (catálogo) + `SecurityService.listen` (validação e taxa) |
| Ferramentas de teste | `Services/DevToolsService` (+$1.000, liberar premium, supermercado demo) |
| Supermercado demo | `Config/DemoStore` (212 itens, 2 andares) |
| Loja (V0.3) | `Config/Products` (mercadorias), `Config/Store` (balanceamento da loja), `Logic/StockLogic` (depósito, pedidos, entrega única), `Logic/ShopLogic` (expositores, clientes, fila, preço, nível), `Services/ShopService`, `World/CustomerVisuals` (bonecos R15), cliente `Controllers/SupplyController` e `StoreController`; perfil `shop` (v7) e conta `business:minimarket` |

Frame local do território: a linha `pz = 0` toca a rua. Use
`City.localToWorld(t, lx, lz)`, `City.worldToLocal` e `City.yaw(t)`; nunca
some offsets de mundo direto.

## Processo de QA (obrigatório)

1. Código + `scripts/check.sh` verde + push.
2. Roteiro numerado (passo, o que fazer, o que esperar) para quem tem o Studio.
3. Resultado em `docs/qa/<rodada>/` com prints e `RELATORIO.md` (OK / FALHOU).
4. Corrigir falhas, nova rodada. Só então declarar pronto e atualizar STATUS.

## Armadilhas conhecidas

- Lune não tem `GetBoundingBox`, `ScaleTo`, `PivotTo`, `WorldPivot`,
  `Terrain:FillCylinder`; o código compartilhado tem caminhos alternativos.
- Módulos puros (`Logic/`, `Core/`) não fazem `require` via `script.Parent` se
  precisarem rodar no Lune; `ItemModel` usa o truque `if script ~= nil`.
- Peças com mais de 2048 studs num eixo são cortadas: divida em ladrilhos.
- `ScreenGui.ZIndexBehavior` sempre `Sibling`. A fonte Gotham não tem ⟳ e ✕.
- `Lighting.Technology` não é scriptável: fica no `default.project.json`.
- No Studio, a trava de sessão do perfil é assumida na hora (lockTimeout 0),
  senão dar Play logo depois de parar expulsava o jogador.
- O Rojo avisa "Could not swap instances Lighting" ao reconectar: inofensivo.
