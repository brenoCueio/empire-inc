# Plano de recompensas, retenção, eventos e economia premium (V50)

Texto integral da diretriz: `docs/prompts/DIRETRIZES_2026-12-29.md`, seção 3.
Entra depois da R1 do realismo, sem parar o shopping. Nada aqui cria ou ativa
produto pago em Robux nem toca na produção.

## O que já existe

| Tema | Hoje |
| --- | --- |
| Relógio | O servidor usa `os.time()` (UTC). Não há relógio de jogo único para recompensas |
| Códigos | Só o código de teste BRENODINHEIROTESTE (`Config/AdminCodes`, servidor, só DEV e TESTE, só o UserId do Breno). Não há códigos promocionais oficiais |
| Diamantes | Campo `personal.diamonds` no perfil e indicador no HUD. **Nenhum código concede diamantes hoje** (conferido: nenhuma soma em `diamonds` fora da migração) |
| Missões | 12 objetivos de médio e longo prazo pagam $ e XP, nunca diamantes |
| Livro-caixa | Ledger com id único por transação (base da proteção contra duplicação) |
| Calendário, sequência, eventos, painel do presente, painel admin | Não existem |

Correção feita agora: o GDD dizia que diamantes viriam de "conquistas raras,
ranking semanal". Isso contrariava a política nova e foi trocado pela regra
oficial.

## Estado

| Parte | Código | Testes automáticos | Publicado na TESTE | Visto na tela |
| --- | --- | --- | --- | --- |
| P1 base no servidor | sim | sim (RewardLogicSpec e fumaça) | não | não |

Decisões da P1 (todas configuráveis em `Config/Rewards.luau`):

- O dia vira à meia-noite de Brasília (UTC−3), igual para todos os servidores.
- A sequência conta dias de **acesso**; o prêmio da sequência só vale no próprio dia.
- `profile.rewards` é opcional, sem subir a versão do perfil. A marca do dia e o prêmio ficam na mesma tabela: um salvamento grava os dois ou nenhum.
- Prêmio que não cabe (inventário, depósito cheio ou sem doca) fica reservado e entra sozinho.
- Presente colocado tem a marca `g` na planta: vender devolve ao inventário, nunca dinheiro.
- Dinheiro medido em minutos de loja no nível do jogador, com teto de 60 min por dia; a média do ano fica abaixo de 25 min por dia.
- O impulso de movimento só gasta tempo com a empresa aberta e divide o teto de +100% com a divulgação.
- Datas simuladas (`DevCommand "reward"`, 1 a 10) só no Modo de teste, cujo perfil nunca é salvo.

## Ordem (depois da R1)

**P1. Base no servidor.**
- **Relógio único de recompensas:** `RewardClock`, em UTC, com deslocamento de teste só em DEV e TESTE.
- **Calendário mensal** (`Config/RewardCalendar`):
  - Uma recompensa por data e calendários futuros por `AAAA-MM`.
  - Meses de 28 a 31 dias e ano bissexto, pelo `CalendarLogic` do servidor.
- **Sequência de 7 dias** (`StreakLogic`):
  - Perder um dia reinicia a sequência; a virada de mês preserva.
  - Registra recorde e ciclos completados.
  - Aceita conjuntos semanais diferentes.
- **Perfil novo** `rewards`: `{ claimed = { ["2026-12-29"] = true }, streak, best, cycles, lastDay, history }`.
  - Migração testada, sem perder progresso.
  - Histórico limitado aos últimos 90 resgates.
- **Resgate sem duplicação:**
  - Id da transação `daily_<uid>_<data>` e `streak_<uid>_<ciclo>_<dia>` no Ledger.
  - A trava de sessão do perfil impede dois servidores ao mesmo tempo.
  - O resgate é marcado e salvo antes de entregar o item.
- **Itens recebidos:**
  - Vão para o inventário de construção como "grátis na primeira colocação" (`inventory[itemId] += 1`).
  - Inventário cheio: o item fica guardado no histórico como pendente e é entregue depois.
- **Ferramentas de teste (só DEV e TESTE):**
  - Simular: avançar dia, semana e mês, ano bissexto, perder sequência, resgate duplo, 7º dia, último dia do mês, reconexão, falha de salvamento, inventário cheio e resgate em dois servidores.
  - Os mesmos casos entram como testes de unidade e de fumaça.

**P2. Painel do presente. FEITO em código** (RewardsController, UI/Panel, UI/ItemView); falta ver no Roblox (docs/qa/v50-rewards/ROTEIRO.md).
- Botão de presente no HUD com indicador discreto.
- Abas: Diário, Sequência, Eventos e Códigos (o painel de códigos atual vira aba).
- Calendário do mês com cadeados, dias resgatados, perdidos e de hoje, e destaque dos grandes prêmios.
- Contagem regressiva e barra de 7 dias.
- Ao resgatar:
  - presente abrindo, brilho e som;
  - dinheiro voando até o saldo;
  - o item em 3D girando, num ViewportFrame.
- Uma janela só, sem empilhar avisos.

**P3. Eventos sazonais e códigos oficiais. FEITO em código** (Config/Events, EventService, LiveOpsService, PromoService); falta ver no Roblox (docs/qa/v50-eventos/ROTEIRO.md) e escolher o som ambiente.
- **Eventos:**
  - Cadastro em `Config/Events`: nome, descrição, início e fim, cores, banner, recompensas, produtos, decorações, missões, ambiente, sons, multiplicadores e itens premium opcionais.
  - Ativação automática pelo relógio.
  - Os enfeites só mudam a cidade pública: praça, prédios públicos e iluminação. Nunca o terreno de jogador.
- **Códigos promocionais oficiais:**
  - Validade, total máximo de resgates e limite por jogador.
  - O total global é contado num DataStore com `UpdateAsync`.

**P4. Diamantes e painel administrativo. FEITO em código** (GemLogic, AdminLogic, AdminService, MailService, StatsService); falta ver no Roblox (docs/qa/v50-admin/ROTEIRO.md). Conversão só conta quando houver compra de verdade.
- **Diamantes:**
  - Toda movimentação passa pelo Ledger, numa conta própria.
  - Cada lançamento registra origem, quantidade, destinatário, data e quem autorizou.
  - Fontes aceitas: compra com Robux, ação de administrador, código oficial e campanha manual.
  - Um teste automático barra qualquer outra fonte.
- **Painel administrativo:**
  - Só para contas em `Config/Admins` com papel de operação. Validado no servidor e com registro de cada ação.
  - Ações: calendários, eventos, códigos, campanhas, distribuição, histórico e estatísticas (resgates, retenção D1/D7/D30, moeda emitida, conversão).
  - O painel prepara as ações; as que tocam produção esperam a autorização do Breno.

## Valores (padrões configuráveis, para o Breno decidir)

O calendário e a sequência pagam só em $, itens, caixas, entregas grátis e
impulsos com prazo. Nunca pagam diamantes. Os padrões seguem a economia
medida pelo `EconomySimSpec`, que dá cerca de $600 por hora numa loja inicial:

| Recompensa | Padrão |
| --- | --- |
| Dia comum do calendário | $ equivalente a 10 a 20 min de loja, crescendo com o nível da empresa e com teto |
| Item do calendário | Decoração ou móvel do catálogo, uma por semana |
| Sequência dias 1 a 6 | $ crescente (×1 a ×3 do dia comum) e uma entrega grátis no dia 4 |
| Sequência dia 7 | Impulso de vendas +25% por 30 min mais um item raro |
| Teto de emissão diária | Soma de calendário e sequência ≤ 1 hora de loja do nível do jogador |

Valores de diamante, preços em Robux e quais itens são raros ficam para o
Breno decidir.
