# Plano de multidão em grande escala (100–200 clientes por empresa)

Pedido do Breno (2026-12-29): "mete logo 100 clientes, temos que pensar no
game em grande escala!!!! 200 clientes maximo teto". O jogo normal continua
com `Store.MAX_CUSTOMERS = 12` até haver medição; o teste usa o botão de
lotação do sandbox (12 → 200, roteiro 0bn).

## Como é hoje (e por que não escala)

- Cada cliente é um boneco R15 com Humanoid criado **no servidor**
  (CustomerVisuals), andando com PathfindingService e `MoveTo`.
- Todas as peças do boneco (~16 + roupa + cesta) são replicadas para todos os
  jogadores do servidor, e a física do Humanoid roda no servidor.
- 200 clientes × 10 jogadores = 2.000 Humanoids: inviável no servidor e no
  celular. Na prática o limite atual fica perto de algumas dezenas por
  servidor; o 0bn com 60–200 vai mostrar onde quebra.

## C1: medição do 0bn (2026-12-29, Studio em Play, PC da empresa, test 6628c74)

| Clientes pedidos | fps | p95 do quadro | bonecos na cena |
|---|---|---|---|
| 12–40 | 58–59 | 18–20 ms | até ~45 |
| 60 | 57 | 24,6 ms | 62 |
| 100 | 47–49 | 39–44 ms | 93–98 |
| 150 | 39–40 | 84–93 ms | 126–133 |
| 200 | 29–32 | 136–143 ms | 156–168 |

Memória de 3,55 a 3,85 GB, perto de 3 MB por boneco. A mediana do quadro fica em 17 ms; só o p95 sobe, então o problema são picos (hipótese: criação de bonecos e cálculo de rotas em rajada). Faltam o ritmo do servidor e o celular.

**Por que 200 parou em 168.** Não é um teto de código. A população é chegadas por minuto × tempo dentro da loja. Na demo (2 caixas), com o reforço de chegadas ×3 do botão, a simulação estabiliza perto de 100 clientes (script Lune com a planta da demo, 10 min de jogo): uns 30 entrando, 22 comprando, 10 na fila, 2 pagando e 30 saindo. Quem encontra a fila cheia (5 por caixa) desiste ("Fila cheia demais"). Com o reforço ×6 a simulação chega a ~190–200. No Studio a caminhada real é mais lenta, por isso deu 156–168. Correção na hora: o botão de lotação usa ×6. A conta mostra também que o shopping precisa de caixas suficientes para a lotação (no mínimo 1 caixa para cada ~10 clientes na fila).

## C2 feito (2026-12-29, atrás da chave)

- `Store.CROWD_ON_DEVICE` (desligado no jogo normal). No Modo de teste, o botão
  "Bonecos: no aparelho (C2)" liga para os clientes novos.
- Servidor: cada cliente vira um Model sem peças (marca `EmpireCrowd`) com
  `Crowd` (semente), `Speed`, `Path` e `PathAt` (CrowdPath). Venda, reserva e
  desistência são as mesmas (smoke: 18 vendas, nenhuma reserva acima do
  estoque, zero peças no servidor).
- Aparelho (CrowdController): perto ≤ 40 studs R15 animado (molde
  `EmpireCrowdRig`), médio ≤ 120 boneco de 6 peças, longe nada. Limites PC
  60 + 140, celular 20 + 60, cortados em 25% quando o fps cai.
- Picos: criação de bonecos do servidor em fila (1 a cada 0,12 s) e no máximo
  3 rotas calculadas ao mesmo tempo.
- Medidor (Registrar no F9): `c2=total/completos/simples` e
  `srv=passos por segundo/p95 do passo` do servidor.

## Arquitetura alvo

1. **Servidor guarda só dados.** O cliente da simulação (ShopLogic) já é uma
   tabela: estado, desejos, cesto, reservas. Isso continua igual e continua
   sendo a única fonte de verdade de estoque, reservas e dinheiro.
   Nenhuma Instance por cliente no servidor.
2. **Trajeto em vez de posição.** O servidor calcula o caminho numa grade de
   navegação da loja (gerada do layout, em cache, como o cache de caminhos
   atual) e manda ao jogador um evento curto: `id, pontos, hora de início,
   velocidade, aparência (semente), ação no fim`. Cada aparelho interpola
   sozinho. Tráfego só quando o cliente muda de destino (algumas mensagens por
   minuto por cliente), em vez de posições contínuas.
3. **Cada aparelho desenha o que está perto**, em três níveis:
   - perto (≤ 40 studs): boneco completo com animação, cesta e gestos;
   - médio (40–120 studs): boneco simples (6–8 peças, sem Humanoid, balanço
     por código);
   - longe (> 120 studs) ou fora da tela: nada.
   Limite por aparelho: PC ~60 completos, celular ~20 completos e ~60
   simples (PerfController escolhe pelo fps medido e pela memória). O
   excedente vira boneco simples ou some.
4. **Colisão entre clientes** fica só no desenho (desvio local simples); a
   fila e as prateleiras usam vagas numeradas do servidor, então ninguém
   atravessa ninguém no ponto que importa.

## Vários jogadores com empresas cheias no mesmo servidor

- Teto do servidor `SERVER_CUSTOMER_BUDGET` (ex.: 1.200 clientes-dados),
  dividido entre as empresas abertas na proporção da demanda de cada uma.
  Dados são baratos; o custo real é o passo da simulação, medido no 0bn.
- O dono ausente ou longe (fora do alcance de streaming de todos) passa a
  simulação agregada: compras por minuto sem cliente individual nem trajeto.
- Cada jogador só recebe trajetos dos territórios a até ~250 studs dele.

## Economia: 100 clientes ≠ 100× mais dinheiro

- Separar **presença** (quantos aparecem andando) de **demanda** (compras por
  minuto). A demanda continua vindo de `arrivalsPerMinute`, com o teto
  `MAX_ARRIVALS_PER_MIN`. A presença cresce com o tamanho do empreendimento
  (mais tempo olhando, vitrines, praça de alimentação, cinema).
- No shopping, a visita é do prédio: o fluxo do shopping se divide entre as
  lojas, e cada loja tem o próprio teto de compras por minuto.
- EconomySimSpec ganha um caso "lotação 100": a renda por hora não pode
  passar da curva atual em mais que o previsto pela expansão (área, SKUs,
  nível).

## Etapas

| Etapa | O que entrega | Pronto quando |
|---|---|---|
| C1 | Medição 0bn com 60, 100, 150 e 200 (fps PC e celular, memória e tempo de passo no servidor) | Números anotados no roteiro |
| C2 | Clientes só-dados no servidor e desenho no aparelho com trajetos, atrás de chave de configuração | Venda, reserva e desistência iguais aos testes atuais; smoke verde |
| C3 | Níveis perto/médio/longe e limite por aparelho | 200 clientes com fps aceitável no celular de teste |
| C4 | Teto do servidor, simulação agregada e filtro por distância | 10 jogadores com empresas cheias sem queda de servidor |
| C5 | Presença separada de demanda, fluxo do shopping, EconomySimSpec | Renda por hora dentro da curva |
| C6 | Subir o padrão do jogo normal em degraus (12 → 30 → 60 → 100), cada degrau com medição | Decisão do Breno a cada degrau |
