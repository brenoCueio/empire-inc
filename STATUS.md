# Status do projeto

Atualizado em 2026-12-20.

## Agora: V0.1 (primeira versão jogável) pronta, aguardando teste no Studio

| Item | Estado |
| --- | --- |
| Etapa 0 (base técnica: dados com trava, livro-caixa, compras, ambientes, PT/EN) | Pronta |
| Cidade 3x3 com ruas, calçadas, praça central e 32 terrenos em 4 bairros | Pronta e testada (Lune) |
| Primeiro terreno grátis, escritura salva no perfil, limite de 1 terreno | Pronta e testada (integração) |
| Terreno reaparece em qualquer servidor (escritura → slot livre) | Pronta e testada (integração, 2 servidores) |
| Placas com dono, botão "Meu terreno", painel de Finanças | Pronto; interface só testada no Studio |
| Tutorial com seta dourada até o terreno livre mais próximo | Pronto; interface só testada no Studio |
| Migração de perfil v1 → v2 (tutorial) | Pronta e testada |
| Publicação automática na experiência de TESTE | Script pronto; falta a experiência e a chave (dono) |
| Testes automáticos | 72 de unidade + 35 verificações de integração do servidor |
| Teste manual no Studio (docs/SETUP_WINDOWS.md, seção 6) | **Pendente: dono do projeto** |

## Decisões recentes

- 2026-12-20: monetização comercial forte (vantagens econômicas pagas com teto por categoria, painel de multiplicadores, assinatura). Registrada no GDD e no ROADMAP; implementação a partir da V0.3.
- 2026-12-20: 10 jogadores por servidor (`GameConfig.MAX_PLAYERS`), ajustável depois dos testes de desempenho.

## Pendências do dono

- Pôr **Server Size = 10** nas configurações do lugar (seção 4 do guia).
- Rodar o roteiro da seção 6 de `docs/SETUP_WINDOWS.md` no Studio.
- Criar `Empire Inc. [TESTE]`, preencher `deploy/places.json` e `Environment.PLACE_IDS`, criar a chave só para TESTE (seção 4.1).
- Colocar o UserId do dono em `src/shared/Config/Admins.luau` para usar comandos de teste no ambiente de TESTE.

## Limites conhecidos

- O código do cliente (interface) não roda nos testes automáticos; ele é validado no Studio.
- A checagem de tipos `--!strict` acontece no Studio e no Luau Language Server; o CI não roda verificador de tipos.
- Não há empresas nem construção ainda (V0.2 e V0.3).

## Próximo passo

V0.2: construção em grade com catálogo básico e economia básica (ver ROADMAP.md).
