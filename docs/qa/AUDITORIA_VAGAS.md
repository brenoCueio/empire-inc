# Auditoria V50: ruas, vagas, rampas e acesso

Parte da frente "Construir ruas, vagas e rampas" para o relatório geral da V50,
que a integração mantém. Atualizado em 2027-01-01.

🟢 implementada e validada no jogo · 🟡 implementada, falta teste visual ·
🔵 em desenvolvimento · 🔴 com defeito conhecido · ⚪ não iniciada

"No main" não quer dizer validada: só o que foi visto no Studio leva 🟢.

| Funcionalidade | Estado | Observação |
|---|---|---|
| Vaga com 3 blocos de manobra e holograma | 🟢 | Área de manobra vista no Studio em 2026-12-29 |
| Carros chegando e estacionando no térreo | 🟢 | Visto no Studio em 2026-12-29, dos dois lados |
| Asfalto funcional, 10 pavimentos, aba Ruas | 🟡 | Aba Ruas ainda não conferida na tela |
| Vaga sem ligação com a rua fica parada, com motivo | 🟡 | |
| Compra das vagas pela curva aprovada, sem teto de 40 | 🟡 | Depois da 40ª, +10% por vaga, aprovado provisoriamente |
| Clientes por vaga (3, mais 5 por vaga, teto 200) | 🔵 | Cálculo pronto; ligado só depois da medição de desempenho |
| Oito rampas veiculares | 🟡 | |
| Vagas em qualquer andar, carro subindo a rampa | 🟡 | Troca de carros no 2º piso vista no Studio; falta ver o carro na rampa. Rota até o 3º andar coberta por testes |
| Saída pela rampa de descida (mão única) | 🟡 | O trajeto na tela não tem teste automático |
| Segundo piso de vagas no shopping (40 vagas) | 🟢 | Visto no Studio em 2026-12-29 (v50-tela-4de6fda) |
| Regra de acesso dos objetos, ⚠ e Diagnóstico | 🟡 | Interface sem teste automático |
| Hotel, academia, cinema, oficina, concessionária, banco e lojas do shopping param sem acesso | 🟡 | Caixa eletrônico e guichê só com teste de unidade |
| Recálculo só do andar alterado | 🟡 | Medido fora do Roblox: cerca de 11 ms por mudança no shopping, dividido em quadros |
| Aviso de andar sem elevador | 🟡 | Cadeira de rodas e carrinho de carga |
| Rota de reserva a pé (porta, escada, doca) | 🟡 | Ligada em clientes e funcionários pela integração (d8bbdaf) |
| Funcionário com carrinho usando elevador | ⚪ | |
| Caminhões nas rampas | 🟡 | Barra de altura e inclinação; a física só pode ser vista no Studio (cenas 0ca, depois 0cr) |
| Estacionamento no subsolo | 🔵 | Regras prontas e desligadas; faltam chão, interface e perfil (docs/BASEMENT_PLAN.md) |
| Drive-thru, ciclo básico | 🟡 | Caminho, fila, pedido, cobrança e saída testados no servidor. Falta ver na tela carros, atendente e painel (0dt) |
| Posto: etanol e diesel | 🟡 | Tanques, pedidos e vendas testados no servidor. Falta ver na tela (0pe) |
| Posto: recarga, lavagem, calibrador, cobertura, totem e frentista | 🟡 | Regras, vendas e salário testados no servidor. Falta ver na tela (0px) |
| Posto de combustível, ciclo básico | 🟡 | Regras, venda e compra testadas no servidor. Falta ver na tela carro, mangueira, caminhão e painel (0ps) |
| Estacionamento pago (totem, parquímetro, cancela) | 🟡 | Cobrança testada no servidor. Falta ver na tela o cliente no totem e o painel (0ep) |
| Cancelas, faixas de pedestre e iluminação de garagem | 🟡 | Peças na aba Ruas, com teste de passagem de carro e pedestre. Já no shopping. Falta ver na tela (0rs). |

Contagem simples: 3 validadas, 14 aguardando a tela, 2 em desenvolvimento e 1
não iniciada. Estimativa, pesando a complexidade: cerca de 75% implementado e
15% validado no jogo.
