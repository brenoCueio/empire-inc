# Auditoria V50: expansões do terreno

Parte para o relatório geral da V50, mantido pela integração. 2026-12-29.
Referências: Prompt Mestre V50 ("Terrenos e andares") e diretriz de
infraestrutura §13.

🟢 validada no jogo · 🟡 falta teste visual · 🔵 em desenvolvimento ·
🔴 com defeito conhecido · ⚪ não iniciada

| Pedido | Estado | Observação |
|---|---|---|
| Parcela inicial grátis ligada à rua | 🟡 | Sem registro de conferência na tela desta versão |
| 11 parcelas por dinheiro do jogo, para os lados e fundos | 🟡 | Vizinhança, ordem e saldo conferidos no servidor |
| Parcelas premium sem cortar o acesso à rua | 🟡 | 13 parcelas, laterais e fundo |
| Andares 2 a 7 por dinheiro, 8 a 10 por passe | 🟡 | Confirmação nova; dois toques não compram dois andares |
| Medidas, área, quantidade e benefício permanente antes da compra | 🟡 | No Expandir e na loja premium |
| Área destacada e prévia 3D no terreno | 🟡 | Volume translúcido sobre as parcelas |
| Preço real em Robux | 🟡 | Mostra o preço proposto; cobrança desligada |
| Expansões já pagas preservadas | 🟡 | Persistência coberta por teste em dois servidores |
| Negócios principais cabem sem Robux | 🟡 | 12 parcelas e 7 andares sem passe |
| Terreno extra (grade maior) | ⚪ | "Em breve" na loja; pensado para depois da V1 |
| Subsolo | 🔵 | Regras prontas e desligadas; plano em docs/BASEMENT_PLAN.md |

## Ritmo das compras (simulador)

Conta com 17% do lucro indo para o terreno, comprando do mais barato ao mais caro
as 11 parcelas e os 6 andares (total de $2.006.500). É uma hipótese de
balanceamento, ainda sem dados de jogadores. Nenhum preço foi mudado.

| Jogador grátis | 1ª compra | 3ª | 6ª | 10ª | Tudo |
|---|---|---|---|---|---|
| 15 min por dia | dia 27 | 64 | 126 | 252 | 664 |
| 1 h por dia | dia 7 | 16 | 31 | 63 | 166 |
| 4 h por dia | dia 2 | 4 | 8 | 16 | 41 |

Ponto de atenção: quem joga 15 minutos por dia espera quase um mês pela
primeira expansão. Baixar a primeira parcela é uma decisão do Breno.
