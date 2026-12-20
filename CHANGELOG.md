# Changelog

Todas as mudanças relevantes do Empire Inc. ficam registradas aqui.
Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/).
Versões publicadas na experiência pública só existem com autorização do dono.

## [Não lançado]

### Alterado — monetização e lotação (2026-12-20)

- Monetização passa a ser comercial: Game Passes, Developer Products e assinatura com vantagens econômicas, multiplicadores somados por categoria com teto, painel de multiplicadores ativos, catálogo admin e métricas de conversão (GDD e ROADMAP; código a partir da V0.3).
- Limite inicial de 10 jogadores por servidor (`GameConfig.MAX_PLAYERS`), com teste que garante terrenos livres de sobra.

### Adicionado — V0.1: primeira versão jogável (2026-12-20)

- Cidade original 3x3: ruas com faixas, calçadas, postes, árvores, praça central com fonte, bancos e totem EMPIRE INC.
- 32 terrenos em 4 bairros (Centro, Comercial, Residencial, Industrial) com placas localizadas em PT/EN.
- Reivindicação de terreno validada no servidor (distância, limite, ocupação, saldo); primeiro terreno grátis.
- Escrituras salvas no perfil e materializadas em qualquer servidor; o jogador nasce na frente do próprio terreno.
- Botão "Meu terreno", painel de Finanças (patrimônio pessoal, caixa das empresas, faturamento, despesas, lucro) e avisos na tela.
- Tutorial de introdução com seta dourada até o terreno livre mais próximo.
- Perfil versão 2 com migração automática da versão 1.
- Teste de integração do servidor (`tests/integration/ServerSmoke.luau`) rodando os serviços reais com dois servidores simulados; incluído no CI.
- Publicação na experiência de TESTE (`scripts/publish-test.ps1` e workflow do GitHub), que nunca publica na produção.
- ROADMAP com versões V0.1 a V1.0, economia central, progressão de longo prazo e referências de mecânica.

### Adicionado — Etapa 0: base técnica (2026-12-20)

- Projeto Rojo com estrutura `shared` / `server` / `client` e inicialização de serviços em ordem fixa.
- Ferramentas com versões fixas em `rokit.toml` (Rojo 7.8.1, Selene 0.33.0, StyLua 2.7.0, Lune 0.11.2, Wally 0.3.2).
- `DataService` com trava de sessão, autosave escalonado, salvamento na saída e no desligamento, migrações de esquema, backup diário e recusa de perfis inválidos.
- Livro-caixa (`Ledger`) com contas separadas: patrimônio pessoal e caixa de cada empresa, faturamento, despesas, lucro calculado, auditoria e ids de transação únicos.
- `ReceiptProcessor`: compras com Robux entregues uma única vez, com livro permanente de compras.
- `SecurityService` com validação de argumentos e limite de taxa por remote; catálogo único de RemoteEvents.
- Ambientes dev / teste / produção com prefixo nos DataStores; Studio nunca usa produção; ferramentas de teste desligadas em produção.
- Textos em português e inglês com teste de cobertura das duas línguas.
- HUD mínima (patrimônio, diamantes, ambiente e botão de teste).
- 49 testes automáticos com Lune; CI no GitHub (formatação, lint, testes e build).
- Configuração automática no Windows (`setup.cmd`, `scripts/*.ps1`) e guia em `docs/SETUP_WINDOWS.md`.
- Documentação: `GDD.md`, `ROADMAP.md`, `STATUS.md`, `AGENTS.md`.
