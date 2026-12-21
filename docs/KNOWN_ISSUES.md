# Problemas conhecidos

Atualizado em 2026-12-21. Mantenha esta lista curta e verdadeira: ao corrigir,
remova a linha e registre no CHANGELOG.

## Abertos

| # | Problema | Impacto | Onde mexer |
| --- | --- | --- | --- |
| 1 | Game Passes ainda não criados no Roblox (ids 0 = "Em breve"); "Liberar premium" do 🧪 simula | Só teste | `Config/Passes.luau`, Creator Hub (com autorização) |
| 2 | Grade só tem a precisão de 1 célula (4 studs); meia célula e livre ainda não existem | Construção fina | `BuildController`, `BuildLogic` |
| 3 | Doca não valida acesso de veículo até a rua nem espaço de manobra | Logística V0.3 | `BuildLogic` (planejado na V0.3) |
| 4 | Elevador: o aviso de interação pode ficar atrás do painel aberto | Cosmético | `ElevatorController` |
| 5 | Mezanino: o guarda-corpo é parede baixa (half_wall); ainda não há item "guarda-corpo de vidro" | Cosmético | `Catalog`, `ItemModel` |
| 6 | Desfazer múltiplo e "plantas salvas" (copiar um prédio inteiro) não existem | Conforto | `BuildController` |
| 7 | NPCs, trânsito e carros andando ainda não existem (carros estacionados são decoração) | Esperado até V0.3/V1 | `WorldService`, novo `NpcService` |
| 8 | Interface do cliente não roda nos testes automáticos; só o QA manual pega erros visuais | Processo | `docs/qa` |
| 9 | Depois da migração v3 → v4 as construções antigas somem (o $ é devolvido) | Esperado, uma vez | `ProfileSchema` MIGRATIONS[3] |
| 11 | Clientes NPC: rotas de pathfinding não testadas no Studio; se travarem, a venda acontece igual (a regra não depende do boneco) | Visual | `World/CustomerVisuals` |
| 13 | Picape: física simples (patins sem atrito + velocidade no plano); não inclina em rampas e pode raspar em meio-fio alto. Sem combustível nem colisão com dano | Esperado na V0.3b | `VehicleService`, `VehicleController` |
| 14 | Picape some ao sair do jogo (a carga fica salva e volta ao chamar de novo) | Esperado | `VehicleService` |
| 12 | Caixa é automático; o jogador ainda não atende nem contrata caixa (V0.4) | Esperado | `ShopLogic`, futuro `StaffService` |
| 13 | Freezer próprio não existe: congelados vão na geladeira | Conteúdo | `Catalog`, `Config/Store` |
| 10 | Server Size do lugar precisa ser 10 nas configurações da experiência (não é setado por código) | Lotação | Creator Hub / Studio |

## A confirmar no próximo QA (corrigido sem teste no Studio)

- Trava de sessão no Studio: parar e dar Play em seguida não expulsa mais.
- Botão 🧪 ao lado do saldo abre os botões de teste; "Meu território" livre.
- iPhone: ferramentas em 2 colunas acima do catálogo, longe do botão do Roblox.
- Expandir: botão Sair fixo no rodapé do painel.
- Mezanino com guarda-corpo em todas as bordas abertas (demo com 212 itens).
- Janela encontrando outra parede sem fresta clara.
- Nomes de lugares na borda do mapa em até duas linhas, sem corte.
- Aviso "supermercado montado" fica mais tempo na tela.
