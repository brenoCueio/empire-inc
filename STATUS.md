# Status do projeto

Atualizado em 2026-12-20.

## Agora: Etapa 0 (base técnica) — código pronto, aguardando teste no Studio

| Item | Estado |
| --- | --- |
| Repositório, Rojo, ferramentas com versão fixa, CI | Pronto |
| Inicialização de serviços em ordem fixa | Pronto |
| Catálogo de Remotes + SecurityService (validação e limite de taxa) | Pronto |
| DataService: trava de sessão, autosave, BindToClose, migrações, backup diário | Pronto |
| Livro-caixa com patrimônio pessoal e caixa das empresas | Pronto |
| Compras com Robux uma única vez (livro permanente) | Pronto (sem produtos à venda ainda) |
| Ambientes dev / teste / produção | Pronto (PlaceIds de teste e produção ainda vazios) |
| Textos em português e inglês | Pronto |
| HUD mínima e comandos de teste | Pronto |
| Testes automáticos (Lune) | 49 passando |
| Teste manual no Studio (docs/SETUP_WINDOWS.md, seção 6) | **Pendente: dono do projeto** |

## Portão 1 (fim da Etapa 3) ainda não alcançado

## Pendências e decisões

- Criar a experiência `Empire Inc. [DEV]` e ligar o acesso às APIs no Studio.
- Preencher `Environment.PLACE_IDS` quando existirem as experiências de TESTE e produção.
- Colocar o UserId do dono em `src/shared/Config/Admins.luau` para usar comandos de teste no ambiente de TESTE.
- A checagem de tipos `--!strict` acontece no Studio e no Luau Language Server; o CI ainda não roda um verificador de tipos.

## Próximo passo

Etapa 1 · Economia, depois do roteiro de teste da Etapa 0 aprovado.
