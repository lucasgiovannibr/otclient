---
tipo: roteiro-teste
status: vivo
area: containers
versao: "15.40"
---

# Mini windows e containers: roteiro de teste em jogo

Roteiro para conferir com o Canary real (protocolo 15.40) o que mudou em 2026-12-09. Até essa data tudo foi testado
só offline (`powershell -File tools\run_lua_tests.ps1 -Suite containers`, 11/11, e capturas); nada abaixo foi executado em jogo.

Regras, pacotes e diferenças: [analise](analise.md). Bytes: `docs/referencia/protocolo-rede.md` (seção Containers).

## Regras do servidor que o teste precisa respeitar

- `canary.exe` de 2026-12-09 em `canary-main` (trata o 0x75). Com um exe anterior, ordenar cai no caminho antigo
  (opcode 224) e "Move to Obtain Containers" não faz nada.
- 0x75 tem limite de 500 ms (`isUIExhausted`): duas ações seguidas rápidas recebem "You are exhausted."
  (sem efeito na janela).
- Ordenar só vale para container aberto pelo jogador; falha do servidor responde "Sorry, not possible."
- Mover para Obtain exige container desbloqueado; com "aninhados" percorre até 100 containers. Só move o que tem
  container de Obtain definido para a categoria do item; se nada se mover, "Sorry, not possible."
- Containers de Loot e Obtain são definidos em **Manage Containers** (menu do personagem "Manage Loot Containers",
  módulo `game_quickloot`).

## Preparação

1. Fechar cliente e servidor; subir o servidor e conferir no log "Allowed client protocols: 15.40" e
   "Weapon proficiencies loaded!".
2. Entrar com 1540. Personagem com: mochila principal com itens variados (gold, poções, armas, uma mochila dentro
   com mais itens), 2 mochilas vazias para servir de Loot/Obtain, um item embrulhado (ex.: móvel comprado na Store)
   e algo no Store inbox de categorias diferentes.
3. Deixar `otclient.log` aberto para ver erros Lua.

## Moldura e botões

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 1 | Abrir a mochila principal | Janela pisca borda branca 2 px (acende e apaga ~350 ms) e para | |
| 2 | Passar o mouse em fechar, minimizar e "subir" (numa mochila interna) | "Close this window", "Maximise or minimise window", "Show higher container" | |
| 3 | Duplo clique no título | Minimiza (19 px); duplo clique de novo restaura a altura anterior | |
| 4 | Botão de cadeado (extra do OTClient, não existe no oficial) | Trava/destrava arrastar e redimensionar, como antes | |
| 4a | Ampliar o cabeçalho (print) | Botões 12×12; [subir][min][fechar] encostados; [busca][menu] encostados; 4 px entre grupos; cadeado 4 px à esquerda | |
| 4b | Redimensionar a mochila, minimizar, abrir/fechar outras janelas, maximizar | Volta exatamente à altura de antes de minimizar | |
| 5 | Fechar pelo X; abrir a mochila interna e usar "subir" | Fecha; "subir" troca para o container pai na mesma janela | |

## Alturas (ContainerWidget.qml)

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 6 | Abrir mochila com 1 a 4 itens | Abre com uma linha (66 px de janela) | |
| 7 | Abrir mochila vazia | Abre no mínimo (60 px) | |
| 8 | Arrastar a borda de baixo para cima e para baixo | Mínimo uma linha; máximo todas as linhas da capacidade (20 slots = 5 linhas) | |
| 9 | Abrir o Store inbox (com páginas) | Rodapé "Page 1 of N"; mínimo 84 px | |

## Arrastar itens

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 10 | Arrastar um item sobre outra mochila aberta | Contorno branco de 1 px na janela; marcador no slot 0 (ou no 1º slot vazio com ordenação manual) | |
| 11 | Arrastar sobre um container travado (corpo de criatura aberto, Reward Chest) | Contorno vermelho; soltar é recusado | |
| 12 | Soltar o item na mochila | Item entra; contorno e marcador somem | |
| 13 | Mover uma pilha parcial (Ctrl/Shift) | Quantidade escolhida chega; servidor não reclama (0x78 com o byte final) | |

## Ordenação (0x75 ação 0)

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 14 | Menu da mochila → Name crescente | Itens por nome A→Z, numa só ação (sem vários movimentos visíveis) | |
| 15 | Repetir com Name decrescente, Weight, Expiry e Stack Size, nos dois sentidos | Ordem muda conforme o critério | |
| 16 | Ligar "containers primeiro" e ordenar | Mochilas internas vêm antes dos demais itens | |
| 17 | Ligar "aninhados" e ordenar | Aparece "Confirmation to Sort Nested Containers"; Yes ordena também as internas; No não faz nada | |
| 18 | Marcar "não mostrar de novo" e aceitar; ordenar de novo | Na segunda vez não pergunta | |
| 19 | Ordenar duas vezes em menos de meio segundo | Segunda recebe "You are exhausted." | |

## Move to Obtain Containers (0x75 ação 1)

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 20 | Em Manage Containers, definir uma mochila vazia como Obtain de Gold e Potions | Mochila definida | |
| 21 | Menu da mochila principal → Move to Obtain Containers | Gold e poções vão para a mochila de Obtain; o resto fica | |
| 22 | Ligar "aninhados" e repetir com gold dentro da mochila interna | Confirmação "Confirmation to Move Items to 'Obtain' Containers" (3 linhas); Yes move também o de dentro | |
| 23 | Repetir sem nenhum item de categoria com Obtain | "Sorry, not possible." | |

## Marcadores de slot

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 24 | Ver a mochila de Loot/Obtain dentro de outra | Ícone pequeno no canto inferior direito do slot | |
| 25 | Mouse sobre o ícone | "Loot container for:" / "Obtain container for:" e as categorias; se for os dois, as duas listas | |
| 26 | Item embrulhado | Ícone de caixa; tooltip "Wrapped Item" | |
| 27 | Pilha com número (ex.: 50 gold) num container marcado | Ícone sobe para o canto superior direito | |

## Store inbox

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 28 | Mouse no botão de menu do Store inbox | "Click here to set filters for your Store inbox." | |
| 29 | Escolher uma categoria | Só itens dela; marcação na opção escolhida | |
| 30 | Trocar de página com o filtro ligado | Continua filtrado (0xCC leva a categoria) | |
| 31 | Voltar para "All" | Todos os itens de novo | |

## Depot

| # | Passo | Esperado | Resultado (data, quem) |
|---|---|---|---|
| 32 | Abrir o depot; mouse no botão de busca | "Search for items stored in your depot, stash and your inbox" | |
| 33 | Conferir `otclient.log` e o console do servidor ao fim | Sem erros Lua nem pacote desconhecido | |
