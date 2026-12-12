---
name: otclient-ui-reproducao-prints
description: Deixar uma janela do OTClient igual a prints de referência: medir pixels, escolher imagens oficiais de graphics_resources.rcc, escolher fonte medindo largura, padronizar componentes e comparar lado a lado. Use quando o usuário mandar prints e pedir uma tela igual, ou apontar diferenças de alinhamento, espaçamento, cor, fonte ou tamanho.
---

> Cópia de `docs/skills/otclient-ui-reproducao-prints.md`. Ao alterar uma, altere a outra (ou rode `python tools/sync_skills.py`).

# Skill: reproduzir telas do OTClient a partir de prints

> **Imagem só do oficial:** toda imagem vem de `graphics_resources.rcc` (`D:\OT SERVER\CLIENTES\Imagens Tibia 15.40\rcc\qresource\res\graphics_resources.rcc`). Nunca recortar de print nem editar uma imagem para imitar; se não existir lá, avisar o usuário.

## Objetivo e escopo

Usar quando o usuário mandar prints de um cliente de referência e pedir que uma janela fique "igual",
"exatamente como no print", ou quando apontar diferenças de alinhamento, espaçamento, cor, fonte ou
tamanho. Cobre medição pixel a pixel, escolha de imagens oficiais, escolha de fonte, padronização de
componentes e comparação lado a lado.

## Quando NÃO usar

- Para escolher o padrão de uma tela sem print de referência: `otclient-design-visual`.
- Para obter a imagem em si: ela vem do `graphics_resources.rcc` (ver `otclient-verificacoes-obrigatorias`), nunca recortada do print.
- Para limitações do OTUI/HTML ao reproduzir um detalhe: `otclient-otui-html-limitacoes`.

## Regras e padrões consolidados

- Responder sempre em português.
- Não commitar, não fazer push nem PR até o usuário pedir.
- Toda imagem usada deve ser conferida contra `graphics_resources.rcc/images` (inclusive
  `images/skin/classic/` e `images/dynamic/`). Se a oficial existir, usar a oficial.
- Quando não existir imagem oficial, recortar do print do usuário e **avisar** na resposta
  (exemplos: abas da Forge, `forge-empty.png`, ícone de transferir coins da Store).
- Padronizar componentes no módulo editado: checkbox, select (ComboBox), scrollbar, botões e cores
  de texto. Não deixar um controle antigo ao lado de um novo.
- Scrollbar sempre **dentro** da moldura de 1px do painel, com a borda clara aparecendo à direita
  (`VerticalQtScrollBar` tem margem 1; em HTML a área com `overflow: scroll` e borda direita recua a
  barra sozinha via `uihtml.lua`).
- A mesma regra vale para qualquer objeto encostado numa área com borda (botão X de busca, ícone,
  botão): ele recua 1px para a moldura continuar visível.
- Testar todos os estados de cada controle: marcado/desmarcado, ativo/desativado, hover, pressionado,
  selecionado, com e sem saldo, vazio e cheio.
- Cores de texto recorrentes: `#c0c0c0` (texto normal), `#909090` (títulos e cabeçalhos), `#f4f4f4`
  (selecionado e descrições), `#d33c3c` (vermelho de custo/erro), `#3cd33c` (verde positivo).
- Fonte padrão das janelas: `Verdana Bold-11px`. Escolher outra só depois de medir a largura do texto
  no print (ver checklist).
- Itens e sprites ampliados só em fator inteiro (2x, 3x) para continuarem nítidos.
- Quando restar diferença de 1 a 3 px ou de fonte que não dá para eliminar, dizer qual é e onde.
- Toda tela criada ou refeita já sai em inglês e português (regras em `otclient-modulo-janela`, "Tradução").
  Os prints são do cliente em inglês: comparar em inglês e conferir o português à parte.
- Ao mudar algo descrito no guia, atualizar `docs/` na mesma tarefa.

## Checklist / fluxo de trabalho

1. Converter os prints para PNG e anotar o tamanho de cada um.
2. Ampliar (4x a 6x, sem suavizar) os trechos relevantes para ver bordas e textos.
3. Medir bordas por varredura de pixels claros (>=100) e escuros (<=45) em linhas e colunas fixas.
   Isso dá posição e tamanho de molduras, cards, botões e listas.
4. Se o print recebido for do **nosso** cliente, localizar o trecho nas nossas capturas por
   correlação (template matching) para saber exatamente qual widget é.
5. Listar imagens candidatas em `graphics_resources.rcc` e comparar pixels com as atuais.
6. Escolher fonte medindo `getTextSize().width` de frases do print em várias fontes, dentro do
   cliente (o teste offline imprime as larguras), e pegar a que bate.
7. Implementar com posições absolutas medidas a partir da janela (margens a partir de `parent`).
8. Capturar o cliente (teste offline), recortar a janela na mesma origem do print e montar
   imagem lado a lado ampliada.
9. Corrigir diferenças em rodadas curtas e recapturar até bater.
10. Conferir todos os estados, os textos longos e as listas vazias.
11. Adicionar o português em `data/locales/pt.lua` e capturar a tela também em português.
12. Atualizar o guia e informar diferenças que restaram.

## Exemplos já resolvidos

- **Exaltation Forge**: refinamento "por blocos". Cada bloco (topo, painel de seleção, requisitos,
  descrição, rodapé) foi recortado da referência e da captura com a mesma origem e comparado.
  Abas recortadas dos prints (36px de altura, Fusion com 118px).
- **Forge, Conversion**: cabeçalho ganhou a linha escura fina (imagem `conversion-header-line.png`),
  colunas da ponta com 152px, caixas de custo alinhadas à caixa do item, quadriculado cobrindo só
  o miolo do botão desativado (borda visível).
- **Store**: janela de 780x537 medida a partir de quatro prints (Home, Premium Time, Blessings,
  Bundles). Menu com botões `button-grey-up/down`, painéis com `2pixel-up-frame-borderimage`,
  listas com `1pixel-down-frame`, preço com fundo escuro (`ui/price-box`).
- **Confirmation of Purchase**: segue o `StorePurchaseConfirmationDialog.qml` da 15.40 (380 de largura, Buy/Cancel),
  não o print antigo de 384x210 com Yes/No. Regras em `docs/referencia/catalogo-modulos.md` (Store).
- **Cuidado com nomes de fonte**: o nome usado é o `name:` de dentro do `.otfont`, não o nome do
  arquivo. `Verdana Bold-11px-low-space.otfont` se chama `Verdana Bold-11-px-lowspace`; com o nome
  errado o cliente cai na fonte padrão em silêncio (só aparece "Font ... not found" no log).
- **Gift Tibia Coins**: 280x238, botão deslizante quadrado (`default-scroll: true`).
- **Tooltip global**: fonte `Verdana Bold-11px-new`, fundo `#c0c0c0`, texto `#3f3f3f`, borda preta,
  padding 4, aplicado no cliente todo em `modules/corelib/ui/tooltip.lua`.
- **Try Hireling Dress** (752x466): o print vinha ampliado 1,07x; reduzido para a escala nativa (768x482),
  achada pela repetição do piso (64px), as medidas passaram a bater pixel a pixel.
- Painéis `MiniPanel` têm título 3px mais alto que o oficial: usar `tryhireling-panel.png` com
  `image-border-top: 19`. Abas de cor: bisel claro em cima e à esquerda, escuro à direita, 1px entre elas.
- `tryhireling-floor.png` é recorte de print do cliente oficial (quatro blocos de piso diferentes, não há
  imagem em `graphics_resources.rcc`): avisar antes de distribuir ou commitar.
- **Imagens do cache oficial**: ícones de categoria e figuras de produto da Store foram identificados
  no cache do cliente oficial instalado (depois o usuário pediu que a Store usasse só a URL).
