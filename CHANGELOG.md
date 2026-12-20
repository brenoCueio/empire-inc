# Changelog

Todas as mudanças relevantes do Empire Inc. ficam registradas aqui.
Formato baseado em [Keep a Changelog](https://keepachangelog.com/pt-BR/1.1.0/).
Versões publicadas na experiência pública só existem com autorização do dono.

## [Não lançado]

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
