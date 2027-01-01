# Roadmap — Empire Tycoon Inc.

Detalhes de design de cada item estão no [GDD.md](GDD.md). O estado atual está
no [STATUS.md](STATUS.md).

**Regra:** cada etapa termina com algo jogável e testável. Nenhuma fase começa
antes de a anterior passar no seu portão. Nada vai para a experiência pública
sem autorização expressa do dono.

## Versões jogáveis (prioridade atual)

A primeira versão jogável vem antes de qualquer sistema complexo. Cada versão é
pequena, estável e testável no ambiente de TESTE pelo app do Roblox.

| Versão | Conteúdo | Etapas cobertas | Estado |
| --- | --- | --- | --- |
| V0.1 | Cidade com ruas e 32 terrenos, primeiro terreno grátis, placas, dinheiro inicial, painel financeiro, "Meu terreno", tutorial com seta, salvamento | 0, 2 (parte), 8 (parte) | Pronta e testada no Studio |
| V0.2 | (reprovada no Studio e refeita: construção, HUD, catálogo, frente para a rua, escala, paredes nas bordas, itens de logística, supermercado demo) Empire City orgânica (ruas curvas, relevo, prédios, bairros, endereços, dia/noite, mapa e destino), território 5×5 parcelas de 80 studs com expansão por $ e Game Pass, 10 andares, construção em grade (câmera livre, catálogo, girar, vender, pintar, escadas, elevador), biblioteca de assets | 1, 2, 3 | Aprovada no QA do Studio (docs/qa/r2-176f4e2); publicada em TESTE |
| V0.3 | Minimercado + logística manual: centro de distribuição com catálogo de caixas a preço tabelado, picape, carga e descarga na doca, depósito (porta-paletes), reposição manual; abrir a empresa, caixa, NPCs visitantes, faturamento, despesas e lucro, melhorias e equipamentos. Plano detalhado: [docs/V0.3_PLAN.md](docs/V0.3_PLAN.md) | 4 (parte), 5 (parte) | Planejada |
| V0.4 | Logística automática inicial (estoquista, reposição automática, van) + multiplayer e salvamento reforçados: vários jogadores, trocas de servidor, recuperação de falhas, testes com amigos | Portão 1 e 2 | |
| V1.0 | Tudo integrado: tutorial completo, PC e celular, PT/EN, restaurante e concessionária, loja com Game Passes, Developer Products, assinatura e multiplicadores visíveis (sem publicar sem autorização) | 6 a 9 | |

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
| Lançamento | 8 · Interface e loja | Interface final, tutorial, celular, loja comercial (passes, produtos, assinatura, multiplicadores com teto), convite por link | Fluxo completo só com toque; compras idempotentes |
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

## Economia central (registrado em 2026-12-20, implementação gradual)

Tudo administrado pelo servidor. Nada aqui atrasa a V0.1.

| Peça | Primeira versão | Evolução |
| --- | --- | --- |
| Catálogo modular único (terrenos, materiais, equipamentos, móveis, veículos, mercadorias) | V0.2 | Centenas de itens só com dados, sem mexer nos serviços |
| Tabelas de preço configuráveis (compra, venda, revenda, manutenção, produção) | V0.2 | Ajuste pelo painel admin |
| Fornecedores NPC com preço de compra e prazo | V0.3 | Vários fornecedores, contratos, entrega por veículo |
| Estoque com limite de depósito, tamanho por unidade e doca | V0.3 | Depósitos maiores, logística física |
| Demanda dos NPCs por produto, qualidade, atendimento e preço | V0.3 | Concorrência entre empresas por bairro |
| Salários, manutenção, energia e capacidade de produção | V0.3 (manutenção) | V1.x (salários, energia, fábricas) |
| Registro de todas as transações (livro-caixa) | Pronto (Etapa 0) | Métricas agregadas |
| Controle de inflação: sumidouros (manutenção, impostos, licenças), teto de saldo, limites de oferta e demanda | V0.3 | Ajuste fino com o simulador |
| Painel admin protegido para ajustar parâmetros | V0.4 | Ajuste ao vivo só em DEV/TESTE; produção com autorização |
| Métricas (dinheiro em circulação, patrimônio, faturamento por empresa, comportamento) | V0.4 | Painel de métricas |
| Mercado entre jogadores | v2.x | Depende de TransactionService com escrow |

## Progressão de longo prazo (6 a 12+ meses)

Primeira empresa rápida e divertida; chegar ao bilhão leva meses de estratégia,
sem dificuldade artificial e sem pressão enganosa; quem paga avança mais rápido.

| Peça | Quando |
| --- | --- |
| Níveis de empresa e de patrimônio | V0.3 |
| Missões de introdução e metas permanentes | V0.3 / V1.0 |
| Desbloqueio gradual de empresas, terrenos, equipamentos e tecnologias | V1.0 |
| Licenças de negócio (custo e requisitos) | V1.0 |
| Conquistas de curto, médio e longo prazo | V1.x |
| Rankings globais e entre amigos | V1.2 |
| Eventos econômicos (alta de demanda, crise de fornecedor, feriados) | V1.1 |
| Limite de ganho passivo e offline | V0.3 (regra), V1.x (ajuste) |
| Simulador econômico automatizado (tempo até cada patamar por estratégia) | V0.3, rodando no CI |
| Ferramentas admin de economia | V0.4 |

## Referências de mecânica (só ideias, nada copiado)

Prints enviados pelo dono (Build a Bank e Retail Tycoon 2). Usamos apenas
mecânicas de gênero; visual, nomes, interface e modelos são próprios.

| Mecânica | Onde entra |
| --- | --- |
| Inventário com preço de compra e venda, tamanho por unidade, limite do depósito e doca | V0.3 |
| Caixa com tempo de atendimento por item; prateleiras por produto | V0.3 |
| Notas da loja (decoração, limpeza, filas, acessibilidade) que pesam na escolha dos NPCs | V0.3 |
| Funcionários por função (caixa, repositor, faxineiro) com nível, XP, salário por minuto e zonas | V1.x (Etapa 5) |
| Segurança com nota e eventos de roubo | V1.x |
| Veículos com carga, velocidade e manobra diferentes | V1.x (logística física) |
| Permissões por jogador no terreno | V1.x, base para Sociedades (v2.0) |
| Calendário de recompensas, códigos e bônus limitado por amigo no servidor | V1.x |

**Atualização de 20/12/2026:** vantagens pagas agora são permitidas (pacotes de
$, multiplicadores, entrega imediata), com tetos e transparência.

## Monetização comercial (registrado em 2026-12-20)

Detalhes no GDD, seção Monetização comercial.

| Peça | Quando |
| --- | --- |
| `Config/Products` (catálogo de produtos) e `BenefitLogic` (soma por categoria com teto), com testes | V0.3 |
| Painel "Multiplicadores ativos" no HUD | V0.3 |
| Game Passes (VIP, Lucro em Dobro, Produtividade, Depósito, Equipe, Terreno Extra, Gerente Noturno, Construtor Pro, Garagem) | V0.4 a V1.0 |
| Developer Products (pacotes de $ proporcionais ao progresso com limite diário, impulsos temporários, atalhos, diamantes) | V0.4 a V1.0 |
| Assinatura Empire Prime (Roblox Subscriptions) | V1.0 |
| Painel admin de produtos, preços, tetos, conversão e receita | V1.0 |
| Simulador: tempo até cada patamar para "sem compras", "VIP" e "compras pesadas" | V0.3, no CI |
| Limite de jogadores por servidor: 10, ajustável | V0.1 (configuração) |


## Diretrizes de 2027-01-01: expansão empresarial e fornecedor

Ver GDD, seção "Expansão empresarial, máquinas funcionais e fornecedor", e os
textos em `docs/prompts/DIRETRIZ_2027-01-01_*.md`. Frentes:
- "Reformular fornecedor e compras": segunda diretriz, seções 1 a 8.
- "Criar máquinas automáticas de venda": primeira diretriz, seções 1, 2, 19,
  22, 24 e 25; segunda, 11 e 18.
- "Reestruturar catálogo do modo Construir": missões fora da tela, menus e
  ajuda (segunda, 9, 10 e 21).
- Integração: funcionários por categoria, produção da cozinha com receitas e
  ingredientes (começa pelo restaurante do shopping), e o resto na ordem de
  prioridade das diretrizes.
