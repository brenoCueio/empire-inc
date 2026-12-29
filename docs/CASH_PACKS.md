# Pacotes de dinheiro: impacto na economia (gerado por tools/cash_packs.luau)

Regra oficial do Breno (2026-12-29): valores fixos, iguais para todos, preços ajustáveis em Config/CashPacks. **Nada está ativo**: os produtos não existem no Roblox e a compra é só simulada na TESTE.

Base: curva proposta das vagas (docs/PARKING_CURVE.md), jogador grátis de 1 h/dia. Pior caso para o equilíbrio: tudo o que é comprado vai para vagas. Os números são do modelo, não de jogadores reais.

## Quantas horas de jogo cada pacote vale

No ritmo de ganho daquele dia, sem contar que a compra também acelera o ganho.

| Pacote | Robux | $ por Robux | No 1º dia | No 30º dia | No 180º dia |
|---|---|---|---|---|---|
| $5.000 | 99 | $51 | 1,7 h | 0,2 h | 0,1 h |
| $10.000 | 190 | $53 | 3,4 h | 0,4 h | 0,1 h |
| $50.000 | 290 | $172 | 17,2 h | 2,1 h | 0,6 h |
| $100.000 | 490 | $204 | 34,4 h | 4,1 h | 1,3 h |
| $500.000 | 790 | $633 | 172,0 h | 20,7 h | 6,3 h |
| $1.000.000 | 1490 | $671 | 343,9 h | 41,5 h | 12,6 h |

## Vagas de quem compra no 1º dia

| Compra | 1º dia | 1ª semana | 1º mês | 3º mês | 6º mês | 40ª vaga no dia |
|---|---|---|---|---|---|---|
| Nada | 2 | 5 | 14 | 26 | 36 | 437 |
| $5.000, uma vez | 3 | 6 | 14 | 26 | 36 | 436 |
| $10.000, uma vez | 3 | 6 | 15 | 26 | 36 | 436 |
| $50.000, uma vez | 6 | 9 | 16 | 27 | 37 | 432 |
| $100.000, uma vez | 9 | 11 | 17 | 27 | 37 | 430 |
| $500.000, uma vez | 15 | 16 | 20 | 30 | 38 | 416 |
| $1.000.000, uma vez | 19 | 19 | 23 | 31 | 38 | 404 |
| Multiplicadores (+60%), sem pacote | 2 | 7 | 18 | 32 | 38 | 289 |
| $1.000.000, 5 vezes no 1º dia (7.450 Robux) | 31 | 32 | 34 | 38 | 38 | 339 |
| $1.000.000, 10 vezes no 1º dia (14.900 Robux) | 37 | 38 | 38 | 38 | 39 | 278 |
| $1.000.000, 20 vezes no 1º dia (29.800 Robux) | 39 | 39 | 39 | 39 | 40 | 162 |
| $50.000 toda semana | 6 | 9 | 18 | 29 | 38 | 395 |
| $1.000.000 todo mês | 19 | 19 | 23 | 35 | 38 | 297 |

As 38 primeiras vagas custam $10.173.000 no total; a 39ª, $7.900.000; a 40ª, $14.000.000.
