# Conferência e publicação da V0.3 na TESTE

Data: 21/12/2026, das 13h41 às 13h52 (horário de Brasília). Branch `test` em
6bb3e37 (main e4165db + IDs da TESTE). `scripts\check.ps1`: tudo certo (fumaça
96 ok, 0 falha).

## Conferência no DEV (Studio)

| Item | Resultado | Capturas |
| --- | --- | --- |
| (a) Custo aberta sobe a cada minuto | OK | 01, 02a–02d |
| (b) Avisos do fornecedor por cima do painel | OK | 03a–03c |
| (c) iPhone: letra legível, minimapa escondido | OK (ressalva) | 04a, 04b |
| (d) `[ShopService] volta da loja demorou X ms` | Não apareceu | — |

**(a) OK.** Com a loja aberta e "Custo aberta: $13,00/min", as despesas foram
$3.139 → $3.152 → $3.165 → $3.178 → $3.191, uma leitura por minuto.

**(b) OK.** Os dois avisos aparecem por cima do painel:
- sem caixa na loja: "A caixa da loja não tem $58,00. Faça um aporte.";
- com o depósito cheio: "Depósito cheio. Construa mais porta-paletes ou espere
  vender."

Com o caixa em $10, a cobrança do minuto falhou e a loja fechou sozinha (03d). O
Output registrou `[Economy] recusado ... insufficient_funds (shop.upkeep)`
(aviso, não erro).

**(c) OK com ressalva.** No iPhone 14, os painéis Minha loja e Fornecedor têm
letra legível e o minimapa some com o painel aberto. Ressalva: o título do
painel fica um pouco atrás da barra do Roblox (botões de menu e chat).

## Publicação

1. `rojo build default.project.json -o build/EmpireInc.rbxl`.
2. Abri o arquivo no Studio e usei **Publicar como > Empire Inc. [TESTE] >
   Substituir**, depois **Conceder permissões e publicar**.
3. A experiência continua privada ("Disponível apenas para você e seus
   colaboradores"). Nada foi lançado ao público.

## No app do Roblox (PC)

Abri `roblox://experiences/start?placeId=79122430274799` (05). O HUD mostra
"Ambiente: TEST", e o menu tem o botão Minha loja. O perfil da TESTE é o do
Breno, com $570.

Link: https://www.roblox.com/games/79122430274799

## Output

Nenhum erro de script do jogo. Só o aviso esperado `[Economy] recusado ...
(shop.upkeep)` quando o caixa da loja acabou.