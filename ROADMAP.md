# Roadmap — Empire Inc.

Detalhes de design de cada item estão no [GDD.md](GDD.md). O estado atual está
no [STATUS.md](STATUS.md).

**Regra:** cada etapa termina com algo jogável e testável. Nenhuma fase começa
antes de a anterior passar no seu portão. Nada vai para a experiência pública
sem autorização expressa do dono.

## v1 — 10 etapas em 4 fases (estimativa: ~18 semanas)

| Fase | Etapa | Entrega | Pronto quando |
| --- | --- | --- | --- |
| Fundação | 0 · Base técnica | Repositório, Rojo, CI, ambientes, Remotes, DataService com trava de sessão, livro-caixa com contas separadas, livro permanente de compras, PT/EN | Testes automáticos passam; perfil salva, recarrega e migra; segundo servidor espera a trava |
| Fundação | 1 · Economia | EconomyService ligado à interface, relatórios por conta, retirada e aporte | Testes de saldo, teto e concorrência de chamadas passam |
| Fundação | 2 · Terrenos | Cidade em blocos cinza, slots por bairro, escrituras, corretor | 8 jogadores recebem slots corretos; lote some e reaparece ao sair e entrar |
| Fundação | 3 · Construção | Grade, catálogo básico, pré-visualização, validação no servidor, vender e desfazer | Layout de 300 itens volta idêntico; remotes forjados recusados |
| | **Portão 1** | | Perfis salvos sem perda e construção validada no servidor |
| 1ª empresa | 4 · Minimercado, NPCs e logística | Demanda da cidade, escolha entre concorrentes, proteção a iniciantes, fornecedor com picape e doca | Lucro a ±10% da fórmula; carga nunca entra duas vezes; 120 NPCs estáveis |
| 1ª empresa | 5 · Equipe e progressão | Funcionários, delegação da logística, XP, níveis, melhorias, missões | Curva das primeiras 3 h dentro das metas |
| | **Portão 2** | | Lucro a ±10% do previsto e 120 NPCs com servidor estável |
| Conteúdo | 6 · Restaurante | Definição + comportamento do restaurante | Entrou sem alterar nenhum serviço |
| Conteúdo | 7 · Concessionária e andares | Concessionária, cegonha, lotes M/G, andares | NPCs usam andares; test drive sem travar |
| | **Portão 3** | | Empresas novas entram sem alterar os serviços existentes |
| Lançamento | 8 · Interface e loja | Interface final, tutorial, celular, Game Passes de conveniência/personalização, convite por link | Fluxo completo só com toque; compras idempotentes |
| Lançamento | 9 · Beta fechado | 20 a 50 jogadores na experiência de TESTE | Metas de retenção; nenhuma perda de dados |
| | **Portão 4** | | Lançamento público **somente com autorização do dono** |

## Depois da v1

| Fase | Conteúdo | Depende de |
| --- | --- | --- |
| v1.1 | Cafeteria e farmácia; eventos de fim de semana | Contrato de empresas estável |
| v1.2 | Filiais (mesma marca em vários lotes e bairros); visitas e ranking global | Concorrência por bairro |
| v1.3 | Imobiliária: comprar, alugar e vender imóveis | Escrituras e contas separadas |
| v1.4 | Transportadora: frota que entrega para outras empresas | Logística física e delegação |
| v1.5 | Hotel com andares de quartos | Construção vertical |
| v2.0 | Sociedades: sócios, permissões, administração compartilhada, divisão de lucros | TransactionService com escrow |
| v2.1 | Banco: conta, empréstimos, crédito pelo histórico | Contas separadas e auditoria |
| v2.2 | Fábricas que abastecem empresas de outros jogadores | Transportadora + transações entre empresas |
| v2.3 | Shopping center com lojas de vários jogadores | Sociedades + imobiliária |
| v2.4 | Holdings e abertura de capital (prestígio) | Sociedades + banco |
