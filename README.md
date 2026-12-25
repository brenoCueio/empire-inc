# Empire Tycoon Inc.

Simulador empresarial multiplayer para Roblox: construa empresas, dispute
clientes com outros jogadores e transforme um lote vazio num império.
Português e inglês.

> Repositório privado. Nada é publicado na experiência pública sem autorização
> do dono do projeto.

## Começar (Windows)

1. Instale o Roblox Studio e o Git.
2. `git clone https://github.com/brenoCueio/empire-inc.git`
3. Dê dois cliques em `setup.cmd`.
4. Rode `scripts\dev.ps1` e, no Studio, **Plugins > Rojo > Connect**.

Guia completo, com roteiro de testes: [docs/SETUP_WINDOWS.md](docs/SETUP_WINDOWS.md).

## Documentos

| Arquivo | Conteúdo |
| --- | --- |
| [GDD.md](GDD.md) | Game Design Document oficial |
| [ROADMAP.md](ROADMAP.md) | Etapas, portões e expansões |
| [STATUS.md](STATUS.md) | Onde o projeto está agora |
| [CHANGELOG.md](CHANGELOG.md) | Histórico de mudanças |
| [AGENTS.md](AGENTS.md) | Regras para agentes de IA (Claude, Codex) |

## Verificações

| Comando | O que faz |
| --- | --- |
| `stylua src tests` | Formata o código |
| `selene src` | Lint |
| `lune run tests/run` | Testes automáticos |
| `rojo build default.project.json -o build/EmpireInc.rbxl` | Gera o arquivo do jogo |

No Windows, `scripts\check.ps1` roda tudo; o CI do GitHub roda o mesmo a cada envio.
