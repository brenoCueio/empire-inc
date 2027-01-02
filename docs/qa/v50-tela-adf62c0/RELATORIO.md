# Teste na tela — TESTE adf62c0 (main 3d24f67), 01/01/2027

Studio atualizado (version-0f7d2691d8c34f57), Rojo 7.8.1 ligado, lugar DEV
"Empresa do Império [DESENVOLVEDOR]". Todo o teste em **Modo de teste (não
salva)**. Botões e painéis foram conferidos antes, em 847580f.

## 1. Botões e painéis (847580f)

| Painel | Resultado |
| --- | --- |
| Finanças, X | Fecha com um clique. Log: `[Painel] clique 1187 89 processed= true ... EmpireFinance.Panel.Header.Close` |
| Recompensas, X | Fecha |
| Empresa | Abas Tabela de preços, Equipe e Marca abrem; Fechar fecha |
| Expandir | Abre; Sair sai |
| Fornecedor | Abre; Fechar fecha |
| Loja | "Simular por 99 Robux" mostra "Compra simulada concluída", **sem janela oficial da Roblox**; X fecha |
| Mapa completo, Fechar | **Não fecha** (nenhuma linha `[Painel] clique`). A tecla M fecha. Janela do jogo ~1647×678 px, botão em ~(1531,108) |
| Botão "⚠ N" (Diagnóstico) | Com o medidor de Desempenho ligado, o clique não abre nada; com o medidor desligado, abre |

## 2. Construir (resto do 0fy)

- Busca "vaga" e "freezer": texto inteiro, nenhuma letra perdida (OK).
- U/J trocam de andar (Andar 1 ↔ 2 ↔ 3) (OK).
- **PgUp/PgDn não trocam de andar** no Studio.
- **Seta ⬆ do trilho não troca de andar**, com ou sem medidor (BuildController.luau:1640, `Activated`).
- **Seta ⬇ fica escondida atrás do botão "⚠ N"** da HUD.
- O medidor de Desempenho não cobre as setas do trilho (OK).

## 3. Shopping por 30 minutos (adf62c0), 100 clientes escolhidos

Começou 17:01, terminou 17:31 (horário do Breno).

| Minuto | Entraram | Compraram | Desistiram | Técnicas |
| --- | --- | --- | --- | --- |
| 1 | 14 | 0 | 0 | 0 |
| 4 | 38 | 23 | 3 | 0 |
| 8 | 62 | 42 | 8 | 0 |
| 10 | 77 | 53 | 12 | 0 |
| 14 | 99 | 74 | 13 | 0 |
| 16 | 118 | 91 | 15 | 0 |
| 20 | 136 | 108 | 16 | 0 |
| 26 | 176 | 146 | 20 | 0 |
| 29 | 196 | 165 | 22 | 0 |

- Compraram 84%. Motivos no fim: browse 15, missing 7, slowQueue 0, queueFull 0.
- Servidor 43–60 Hz, cliente 40–59 fps.
- **Só 12 clientes simulados ao mesmo tempo** (`clientes: simulados=12`), apesar de 100 no painel Dev. Na rodada cd96aa0 eram 33–42.
- Avisos no começo: maçã, tomate e banana "estragaram na prateleira".

### Finanças por negócio, minuto 21 (lucro $9.360, 65% do faturamento)

Cinema +6.735 · Joalheria +1.586 · Academia +1.266 · Restaurante +897 ·
Moda +662 · Açaíteria +233 · Sorveteria +107 · Lanchonete +30 ·
Cafeteria +17 · Eletrônicos −42 · Banco −228 · **Varejo −1.811**.

- Joalheria, Moda e Cafeteria passaram a vender.
- Eletrônicos ainda só tem despesa.
- O Varejo (supermercado) ficou negativo o tempo todo (−1.853 no minuto 9).

### Restaurante e praça de alimentação

- Olhando de cima por cerca de 12 minutos: os clientes vão aos balcões/caixas
  do salão e pagam ali; ninguém desceu ao supermercado para pagar.
- **Ninguém sentou à mesa**. Depois do balcão, eles vão para a escada/saída.
- Os quadros MH e MI mostram a causa provável: **só mesas, nenhuma cadeira**.
- Tempo de caixa: no caso acompanhado, cerca de 15 s parado no balcão. Fica
  para "Breno testa" se precisarem do número exato.

## 4. Móveis novos (0sk / 0sl)

- Provador: 1/2 com setas na busca "provador"; arara 1/3 (OK).
- Ficha do provador: modelo inteiro na janela, categoria "Funcionalidades,
  Roupas e calçados", sem código (OK).
- Ilha de congelados e freezer vertical: o cartão mostra vidro e fundo escuro
  (OK).
- **Ficha do freezer vertical abre de costas** (bloco branco). Arrastando,
  gira e mostra o vidro; categoria "Funcionalidades, Refrigeração".
- Com o shopping montado (1423/1500 itens) só coube **um** freezer vertical,
  e depois aparece "Limite de itens do território atingido".
- "Comprar e abastecer empresa demo (teste)" com o shopping montado:
  - "Repôs 384 unidades".
  - O Diagnóstico foi de ⚠1 para **⚠96**, com "Caixas sem acesso: 8".
  - O medidor marcou técnicas=2 (blockedCheckout=1, farCheckout=1).
  - Ver jogo_diagnostico_96.jpg.
- **Falta:** abastecer e vender cada peça das levas 1 e 2 num terreno sem o
  shopping.

## 5. Veículos

O shopping tem rampa na rua lateral esquerda, mas os clientes ocupam primeiro
o térreo, e nenhum carro foi visto subindo. **Falta:** as cenas 0ca (12, 13 e
14) e a picape em volta do quarteirão, na versão nova.

## 6. Salvamento

- O saldo real da DEV ($53.690 → $53.828, com renda passiva) voltou igual
  depois de Stop/Play.
- Salvar, sair e voltar com o progresso inteiro: "Breno testa".

## 7. Quadros (regenerados de adf62c0; Q1–Q9/QN1 da manhã de 01/01)

| Quadro | Observação |
| --- | --- |
| MD | OK |
| ME | OK |
| MH | Sem cadeiras; furos pretos no forro |
| MI | Sem cadeiras; furos no forro |
| MJ | Cinema com poltronas |
| MK | Academia com aparelhos |
| ML | **Um pilar tapa metade da câmera** |
| MM | Terraço à noite, vazio: só um banco e as luzes |
| Q1–Q9, QN1 | Setas de frente coerentes em todas as rotações |

## Breno testa

- Salvar, sair e voltar com todo o progresso (fora do Modo de teste).
- Tempo exato de um atendimento no caixa.
