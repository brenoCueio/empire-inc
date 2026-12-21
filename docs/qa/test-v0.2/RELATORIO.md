# Publicação privada da TESTE — V0.2

Data: 21/12/2026, das 10h20 às 10h31 (horário de Brasília). Branch `test`,
commits 81d2de4 + 9ba3f71 (IDs).

- Experiência: **Empire Inc. [TESTE]**, privada (só o dono e quem ele convidar).
  Não foi lançada ao público.
- Universe ID 10792064248, Place ID 79122430274799.
- Link: https://www.roblox.com/games/79122430274799
- `scripts\check.ps1`: tudo certo (fumaça do servidor 77 ok, 0 falha).

## Como foi publicado

1. `rojo build` e **Publicar como > Criar nova experiência** pelo Studio. Ela já
   nasce privada (tela "Disponível apenas para você e seus colaboradores").
2. IDs gravados em `deploy/places.json` e `Environment.luau` (test e main).
3. Gerei o arquivo de novo e usei **Publicar como > Empire Inc. [TESTE] >
   Substituir**. O Studio pediu **Conceder permissões e publicar** para os assets
   da biblioteca. Também recusou publicar enquanto a TESTE estava aberta em outra
   janela do Studio (Criação em equipe): feche essa janela antes.

## Conferido no app do Roblox (PC)

| Item | Resultado |
| --- | --- |
| Abre pelo app (`roblox://experiences/start?placeId=79122430274799`) | OK (01) |
| Dados separados: saldo inicial .000 (perfil novo, prefixo `test_`) | OK (01) |
| "Meu território" livre; botão de testes ao lado do saldo | OK (01, 02) |
| Rótulo "Ambiente: TESTE" | Aparece, mas com pouco contraste sobre a placa (02) |

## Não conferido nesta rodada

O Roblox Player não aceitou cliques automáticos, então não abri os botões de
teste nem o Construir pelo app. Ficam para o Breno conferir jogando:

- botão de testes abre "+.000", "Liberar premium" e "Montar supermercado demo";
- supermercado demo com 212 itens e guarda-corpo em todas as bordas do mezanino;
- Construir no celular com ferramentas em 2 colunas acima do catálogo;
- Expandir com Sair fixo embaixo; canto janela/parede sem fresta;
- nomes da borda do mapa sem corte;
- sair e entrar logo em seguida sem ser expulso.