---
tipo: analise
status: em-andamento
area: containers
versao: "15.40"
---

# Mini windows e containers: análise e plano

Feito em 2026-12-09. Há código alterado no cliente (C++ e Lua) e no Canary local (fonte, build e exe instalado).
Testado **offline com pacotes simulados** (`tests/lua/containers`, 11/11) e capturas de tela; **não testado em jogo**.

## 1. Fontes
| Fonte | Versão | O que deu |
|---|---|---|
| QML extraído do `client.exe` (streams zlib) | 15.40 | `TibiaSidebarWidget` (moldura e botões), `ContainerWidget` (alturas, páginas, marcador de destino), `ContainerSlot` (marcadores), `TibiaStyle` (medidas e cores) |
| `client.en.qm` (`ghidra-scripts/qm_textos.py`) | 15.40 | textos `container_*`, `loot_categories_*`, `obtain_categories_*`, `market_category_*` |
| Tabela protobuf `EContainerSortCriteria` no `client.exe` | 15.40 | valores 0 a 7 do critério de ordenação |
| `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540` e decompilado | 15.40 | 0x6E, 0x75, 0x78, 0xCC |
| Canary (`protocolgame.cpp`, `object_category.hpp`, `ContainerSpecial_t`) | fonte local | o que o servidor manda e lê; categorias do Quick Loot |

## 2. Como funciona no oficial

**Moldura (TibiaSidebarWidget)**: cabeçalho de 15 px, borda de 4 px, minimizada com 19 px. Botões, da esquerda para a direita:
ícone, título (cinza `#909090`), botões próprios da janela (busca, menu), "subir", minimizar/maximizar, fechar.
Tooltips: "Close this window", "Maximise or minimise window", "Show higher container". Duplo clique no cabeçalho minimiza.
Janela nova pisca uma borda branca de 2 px (350 ms acesa, 350 ms apagada).
- **Medidas do cabeçalho** (`RowLayout` do `TibiaSidebarWidget.qml`): margem esquerda 4, direita 3 (os botões encostam na moldura),
  `spacing: 4` entre ícone (12×12), título, grupo próprio da janela e grupo fixo; **dentro de cada grupo `spacing: 0`**.
  Grupo próprio do container: [busca][menu]; grupo fixo: [subir][minimizar/maximizar][fechar]. Todos os botões têm 12×12,
  centrados na faixa de 15 px (topo em 2). Imagens: `skin/classic/exit-button-small-*`, `min-button-small-*`, `max-button-small-*`,
  `container-level-up-*`, `button-contextmenu-12x12-*`; a busca é um `TibiaButton` "verydarkgrey" 12×12 com `icon-search-tiny` (8×8).
  Só há imagem solta e apertada (sem hover). No OTClient a borda direita de um widget é inclusiva: "encostado" é `margin-right: 1`
  e os 4 px são `margin-right: 5`.
- **Cadeado**: **não existe** no oficial. Procurado em todos os 272 QML extraídos e no `client.en.qm`: o único cadeado de
  interface é o das action bars (`actionbar_button_locked_tooltip`); nenhum texto ou botão trava janela da barra lateral.
  O nosso "lock" (travar arrastar e redimensionar) é extra do OTClient; fica como grupo próprio, 4 px à esquerda dos demais.
- **Minimizar/maximizar**: minimizar guarda a altura atual (`maximizedHeight = widgetHeight`) e deixa 19 px; maximizar devolve
  **essa** altura (abrindo espaço encolhendo as outras janelas). Se o conteúdo muda com a janela minimizada, o tamanho novo fica
  guardado para o maximizar (`applyInitialContentHeight`). Duplo clique na faixa de 15 px alterna.
- **Redimensionar**: faixa de 4 px na borda de baixo e o ícone `windowresizer.png` no canto inferior esquerdo (margem 3),
  só com a janela maximizada e quando mínimo < máximo.

**Container (ContainerWidget)**: slot de 34 px + 3 de margem (passo 37), 4 por linha, conteúdo com margens 4/6/7, rodapé de páginas de 24 px.
- Altura ao abrir: `ceil(itens/4) * 37 + rodapé + 10` (mais cabeçalho e bordas): 1 linha = 66, vazio = 60.
- Mínimo: uma linha (`37 + rodapé + 4`): 60 sem páginas, 84 com páginas. Máximo: todas as linhas da capacidade.
- Rodapé: "Page %L1 of %L2"; "+" com "This container has more than %1 pages." quando o servidor indica mais páginas.
- Arrastar item: contorno de 1 px **branco** se o container aceita, **vermelho** se não; marcador no slot de destino:
  em ordenação manual, o primeiro slot vazio; senão, o slot 0.
- Slot: marcador `icon-loot-container.png` (container de Loot/Obtain, tooltip "Loot container for:" / "Obtain container for:" + categorias)
  e `icon-boxed.png` ("Wrapped Item"), no canto inferior direito (superior se houver número de quantidade).
- Store inbox: botão de menu com tooltip "Click here to set filters for your Store inbox." e filtro por categoria.
- Busca do depot: "Search for items stored in your depot, stash and your inbox".
- Menu de ordenação: Name/Weight/Expiry/Stack Size, crescente/decrescente, "containers primeiro", "aninhados";
  "Move to Obtain Containers". Com aninhados ligado, confirmação com "não mostrar de novo".

## 3. Protocolo
- **0x6E** (abrir): cid u8, item, nome, capacidade u8, tem pai, busca no depot, desbloqueado, tem páginas (bools), tamanho u16, primeiro índice u16,
  n itens, **categoria atual do Store inbox u8**, n categorias (`u8 id` + string), **bool movível**, **bool segurado pelo jogador**.
  Antes os quatro últimos eram lidos e descartados; agora ficam em `Container`.
- **Byte de container do item** é máscara de bits: bit 1 → u32 flags de Loot, bit 2 → u32 contador, bit 8 → u32 flags de Obtain (nessa ordem);
  bit 4 → só destaque de loot. Antes era lido como valor único, e combinações (5, 6, 7, 10, 12...) desalinhavam o pacote.
  Flags = `1 << categoria` (`object_category.hpp`: 1 Armors ... 30 Gold, 31 Default/Unassigned).
- **0x75** (cliente): cid u8, ação u8. Ação 0 ordenar: critério u8 (0 Name asc, 1 Name desc, 2 Weight asc ... 7 Stack desc),
  bool containers primeiro, bool aninhados. Ação 1 mover para Obtain: bool aninhados.
- **0xCC** (página): cid u16 índice, **categoria u8**. Antes ia sempre 0 e trocar de página apagava o filtro do Store inbox.
- **0x78** (mover): posição, id u16, stackpos u8, destino, quantidade u8 e um **bool a mais** no oficial (sentido desconhecido; vai 0,
  `ASSUMED(15.40)`; o Canary ignora).

## 4. Diferenças corrigidas (nosso x oficial)
| Item | Antes | Agora |
|---|---|---|
| Byte de container do item | valor único, desalinhava | máscara de bits (`protocolgameparse.cpp`) |
| Filtro do Store inbox | não existia; paginar zerava a categoria | menu de filtro; 0xCC leva a categoria atual |
| Ordenar | extended opcode 224 + movimentos pelo cliente | 0x75 oficial; o antigo fica como reserva se o servidor não responder |
| Move to Obtain Containers | TODO | 0x75 ação 1, com confirmação oficial |
| Marcadores de slot | não existiam | ícones oficiais do rcc com tooltips |
| Tooltips da moldura e da busca | ausentes ou diferentes | textos do `client.en.qm` |
| Altura mínima | 66 | 60 (84 com páginas); abertura conforme o QML |
| Contorno ao arrastar | só vermelho | branco/vermelho + marcador do slot de destino |
| Janela nova | sem destaque | pisca a borda branca (`UIMiniWindow:highlightFlash`) |
| 0x78 | sem o bool final | bool final 0 |
| Imagens dos botões do cabeçalho | folha `miniwindow_buttons` de 14×14 espremida em 12×12, com hover | imagens oficiais 12×12 (`data/images/ui/miniwindow/`), só solta/apertada |
| Espaço entre botões | minimizar–fechar encostados; subir a 2 px; menu a 6 px; cadeado a 1 px; busca a 3/4 px | grupos encostados, 4 px entre grupos (`layoutTitleButtons`) |
| Maximizar | devolvia a altura salva nas configurações (podia ser de outro container no mesmo lugar) | devolve a altura de antes de minimizar; conteúdo novo com a janela minimizada fica para o maximizar |

Canary local (fonte em `D:\canary-fork\canary` e `canary-main`, backup em `D:\OT SERVER\backup\containers-0x75-2026-12-09\`):
`parseContainerAction` passa a tratar 0x75 (`Game::playerSortContainer`, `Game::playerMoveContainerContentToObtain`). Build OK em
`D:\canary-build\bin\canary.exe`, instalado em `canary-main` em 2026-12-09 (anterior em `backup-exe/2026-12-09-containers-0x75/`). Com um exe antigo, a ordenação cai no caminho antigo (opcode 224) e "Move to Obtain" não faz nada.

## 5. Etapas
- [x] Leitura de 0x6E e do byte de container
- [x] Envio de 0x75, 0xCC com categoria, 0x78 com bool final
- [x] Textos, marcadores, alturas, contorno, piscada
- [x] Canary: 0x75 (fonte e build)
- [x] Cabeçalho com imagens e espaços oficiais; maximizar como o QML (2026-12-09)
- [x] Testes offline (`powershell -File tools\run_lua_tests.ps1 -Suite containers`, 11/11)
- [x] Trocar o `canary.exe` (servidor fechado, backup; protocolo 1540)
- [ ] Testar em jogo ([roteiro-teste](roteiro-teste.md)): ordenar, mover para Obtain, filtro do Store inbox, marcadores

## 6. Pontos em aberto
- Sentido do bool final de 0x78 (vai 0).
- Origem do "+" de mais páginas (`hasPossiblyMorePages`): não achado no pacote; não implementado.
- Tooltip quando o container é Loot e Obtain ao mesmo tempo: as duas listas juntas (`ASSUMED(15.40)`).
- `bool movível` e `segurado pelo jogador` de 0x6E ficam guardados (`isMovable`, `isHeldByPlayer`), sem uso na tela ainda.
