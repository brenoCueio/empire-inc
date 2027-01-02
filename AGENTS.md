# AGENTS.md — instruções para agentes de IA (Claude, Codex e outros)

Este arquivo vale para qualquer agente que trabalhe neste repositório.
**Assumindo o projeto agora? Comece por [docs/HANDOFF.md](docs/HANDOFF.md).** Leia
também o [GDD.md](GDD.md) (design oficial), o [ROADMAP.md](ROADMAP.md) (etapas e
portões) e o [STATUS.md](STATUS.md) (onde o projeto está agora).
Diretrizes do dono em vigor: [docs/prompts/PROMPT_MESTRE_V50.txt](docs/prompts/PROMPT_MESTRE_V50.txt)
e [docs/prompts/DIRETRIZES_2026-12-29.md](docs/prompts/DIRETRIZES_2026-12-29.md)
(qualidade, shopping demonstrativo, realismo e recompensas; planos em
[docs/REALISM_PLAN.md](docs/REALISM_PLAN.md) e [docs/REWARDS_PLAN.md](docs/REWARDS_PLAN.md)).
Marcas: [docs/BRANDS.md](docs/BRANDS.md).

## O projeto

**Empire Tycoon Inc.** é um simulador empresarial multiplayer para Roblox, escrito em
Luau e sincronizado com o Roblox Studio pelo Rojo. Público internacional:
português (pt-BR) e inglês.

## Regras que nunca podem ser quebradas

1. **Nunca publique na experiência pública (produção)** nem altere configurações
   dela. Publicação só com autorização expressa do dono do projeto, escrita.
   Trabalhe em desenvolvimento (Studio) e teste (experiência de TESTE).
2. **O servidor é a autoridade.** O cliente envia intenções; o servidor valida,
   calcula e salva. Nunca aceite valores de dinheiro, preço ou quantidade vindos
   do cliente.
3. **Dinheiro só muda pelo `EconomyService`**, que usa `Core/Ledger.luau`.
   Nenhum outro módulo altera `cash`, `revenue` ou `expenses`.
4. **Patrimônio pessoal e caixa das empresas ficam separados** (contas
   `personal` e `business:<id>` do Ledger). Lucro é calculado, nunca salvo.
5. **Só o `DataService` (e os adaptadores em `Adapters/`) usa DataStores.**
   Toda leitura-escrita usa `UpdateAsync` via `RobloxDataStore`.
6. **Mudou o formato do perfil? Crie uma migração** em
   `Core/ProfileSchema.luau` (MIGRATIONS[n]), aumente `CURRENT_VERSION` e
   escreva teste. Nunca apague ou renomeie campo sem migração.
7. **Compras com Robux só pelo `ReceiptProcessor`** (livro permanente de
   compras). Benefícios pagos passam pelo `BenefitLogic`: somam dentro da
   categoria, respeitam o teto configurado, aparecem no painel de
   multiplicadores e nunca mudam a divisão de clientes entre concorrentes
   (ver GDD, Monetização comercial).
8. **Todo RemoteEvent novo** entra no catálogo `src/shared/Net/Remotes.luau` e
   é escutado com `SecurityService.listen` (validação + limite de taxa).
9. **Nenhum texto visível escrito direto no código.** Use
   `src/shared/Localization/Strings.luau`, sempre nas duas línguas.
10. **Assets externos** (Toolbox / Creator Store) só pela biblioteca:
    arquivo em `assets/<Categoria>/`, registro em `src/shared/Config/Assets.luau`
    com origem e licença, nenhum script dentro (ver `docs/ASSETS.md`).
    Sistemas críticos nunca vêm de assets externos.
11. **A cidade é código.** Mudanças no mapa vão em `src/shared/Config/City.luau`
    (planta) e `src/server/Core/CityBuilder.luau`; nada de editar o mapa só no Studio.
12. **Etapas com portões:** não comece funcionalidades de uma etapa antes de a
    anterior passar no seu portão (ver ROADMAP.md).

## Como o código está organizado

| Pasta | Vira no Roblox | Conteúdo |
| --- | --- | --- |
| `src/shared` | `ReplicatedStorage.Shared` | Config, tipos, lógica pura, textos, remotes |
| `src/server` | `ServerScriptService.Server` | `Main` (inicialização), `Core/` (lógica pura), `Adapters/`, `Services/` |
| `src/client` | `StarterPlayerScripts.Client` | `Main`, `Controllers/`, `UI/` (tema, câmera), `Mode`, `Territory`, `Net` |
| `assets` | `ReplicatedStorage.AssetLibrary` | Modelos `.rbxm` auditados (ver `docs/ASSETS.md`) |
| `tests` | (não vai para o jogo) | Testes com Lune: `run.luau`, `specs/`, `mocks/` |

- Serviços seguem `init()` e depois `start()`, na ordem fixa de `Main.server.luau`.
  Serviço novo: crie em `Services/` e adicione o nome na lista `ORDER`.
- Lógica com regras (cálculos, validações, máquinas de estado) vai para
  `src/server/Core` ou `src/shared/Logic` como **módulo puro** (sem
  `game:GetService`), com dependências injetadas, e ganha teste em `tests/specs`.
  Módulos puros não fazem `require` de outros módulos.
- Empresa nova: definição de dados + itens de catálogo + comportamento opcional.
  Não altere serviços existentes para isso (GDD, Arquitetura).

## Estilo

- Todo arquivo `.luau` começa com `--!strict`.
- Nomes de código em inglês; comentários e documentação em português.
- Formatação pelo StyLua (`stylua.toml`), lint pelo Selene (`selene.toml`).

## Antes de cada commit

```
stylua src tests        # formata
selene src              # lint (0 erros e 0 avisos)
lune run tests/run      # testes (todos passando)
rojo build default.project.json -o build/EmpireInc.rbxl
```

No Windows: `scripts\check.ps1`. O CI do GitHub roda as mesmas verificações.

## Ao terminar uma tarefa

1. Atualize o `STATUS.md` (o que está pronto, o que falta, como testar).
2. Adicione uma linha no `CHANGELOG.md`, seção "Não lançado".
3. Se o design mudou, atualize o `GDD.md` na mesma alteração.
4. Descreva no commit o que mudou e como foi testado.
