---
tipo: funcionalidade
status: vivo
area: proficiencia
versao: "15.40"
---

# Weapon Proficiency: Reshape (modificar perks) na 15.40

Estado em **2026-12-02**. Levantamento feito no `client.exe` oficial 15.40 (Ghidra, só leitura) e no
`client.en.qm`. O cliente e o Canary já implementam o fluxo (ver "Implementação no cliente" e "Servidor Canary" abaixo); o texto desta seção é o levantamento original.

## Fontes

- Pacotes: `D:\OT SERVER\PARSE-CLIENT\dados-protocolo\pacotes 1540\` (`0xB3`, `0xC4`, `0xBB`).
- Código descompilado: `...\dados-protocolo\decompilado\` (`addr_140687ee0.c` escritor do `0xB3`,
  `addr_140676690.c` leitor do `0xC4`, `addr_140676820.c` leitor do `0xBB`).
- Textos oficiais em inglês: `D:\OT SERVER\PARSE-CLIENT\1540\bin\client.en.qm` (UTF-16 BE; extração de
  strings; trecho de proficiência em 0xB1D00 a 0xB6400).
- Regra pública (22/06/2026, CipSoft, cópia no fansite TibiaRoute "Weapon Proficiency Update"): ver abaixo.

## Comandos do `0xB3` (cliente para servidor), confirmados

Os nomes e números vêm da tabela de enum do client.exe (`WEAPON_PROFICIENCY_COMMAND_*`):

| Valor | Nome | Corpo depois do `u8 comando` |
|---|---|---|
| 0 | GET_PROFICIENCY | `u16 item` |
| 1 | GET_ALL_PROFICIENCIES | nada |
| 2 | RESET_PROFICIENCY | `u16 item` |
| 3 | PICK_PERK | `u16 item, u8 n {u8 nível, u8 posição}` |
| 4 | SHAPE_PERK | `u16 item, [u8 nível, u8 posição]` |
| 5 | REFINE_SHAPED_PERK | `u16 item, [u8 nível, u8 posição]` |
| 6 | MAXIMIZE_SHAPED_PERK | `u16 item, [u8 nível, u8 posição]` |
| 7 | RESHAPE_SHAPED_PERK | `u16 item, [u8 nível, u8 posição]` |
| 8 | SELECT_RESHAPE_OPTION | `u16 item, [u8 nível, u8 posição], u8 opção escolhida` |
| 9 | CLEAR_SHAPED_PERK | `u16 item, [u8 nível, u8 posição]` |

O par `[nível, posição]` é uma lista de 0 ou 1 elemento (o escritor testa "contagem == 1"; nos
mandados reais vem sempre 1). (Levantamento original: o Canary descartava as ações 4 a 9; hoje elas são executadas.)

## Respostas do servidor, estrutura confirmada

- `0xC4` WEAPONPROFICIENCY: `u16 item, u32 xp, u8 n {u8 nível, u8 pos}` (perks escolhidos) e **depois
  `u8 m {u8 nível, u8 pos, u16 X, u8 rank}`** (perks modificados). (Originalmente o OTClient ignorava a segunda lista e o Canary só a mandava vazia; hoje ambos a tratam no 15.40.)
- `0xBB` SHAPEDPERKRESHAPEOFFERS: `u16 item, u8 nível, u8 pos, u8 n {u16 X, u8 rank}` (as ofertas). No
  OTClient o `0xBB` é Task Hunting; a janela precisa de tratamento por contexto.
- `0x5C` já está implementado.

## O que ainda não se sabe (impede implementar)

1. **`X` (u16)**: identifica o efeito do perk modificado. O cliente converte `X` em um `std::variant` de
   perks (`TCriticalHitChanceProficiencyPerk`, etc.) e calcula o valor pelo `rank` (0 a 10). A tabela
   `X` para tipo de perk, elemento e valor por rank **não está no JSON** e fica dentro do exe
   (ou é derivada dele). Sem ela o servidor não sabe o que sortear nem o cliente o que mostrar.
2. **Custos**: não trafegam em pacote. Públicos: 1º slot 250 dust (precisa Proficiency Level 3); 2º slot
   1.000 dust (precisa arma dominada); refinar custa um pouco mais a cada passo; "maximise" gasta
   **Lunar Ascension Orbs** (moeda nova, ver `Lunar Ascension Orbs` no qm); reshape tem preço próprio.
   Valores de refinar, de maximise e de reshape **não foram achados**.
3. **Ranks**: 0 a 10 ("Effect at Rank 0" e "Effect at Rank 10" nos tooltips); o texto fala em "rank máximo %2".
4. Quantas ofertas por reshape: o texto usa `%1`; a fonte pública diz **3**.

## Regras públicas (TibiaRoute, CipSoft, 22/06/2026; estava em test server)

- Até 2 slots por árvore; só dentro de protection zone.
- 1º: 250 dust e Proficiency Level 3. 2º: 1.000 dust e arma dominada.
- Modificar sorteia um efeito no valor mínimo, com moldura nova. Refinar sobe um passo por vez. Item
  negociável de loot leva ao máximo. Reshape: 3 efeitos novos, trocar ou manter, pequena chance de começar
  em rank maior. Limpar volta ao perk original de graça, com confirmação.
- Cada upgrade de limite de dust na Forge passa a dar +20.

## Textos oficiais (inglês) do fluxo

- Modify: "Do you want to spend %1 [dust] to modify this perk?"; "You can modify up to %1 perks, replacing
  their bonus with another randomly selected one. Once modified, you can further shape your perk. Refine
  the perk's rank up to a maximum of %2 or replace its bonus with another. You can always restore the perk
  to its original state and choose another one to modify."
- Refine: "Each time you refine a perk, its rank increases by 1, also boosting its power. The maximum rank
  is %1." / "Do you want to spend %1 [dust] to refine this perk?"
- Maximise: "Refine this perk to the maximum rank of %1 to create its most powerful version." / "Do you
  want to spend %1 [orb] to maximise this perk?" / "Not enough Lunar Ascension Orbs available."
- Reshape: "Reshaping allows you to replace your current shaped perk. You will be presented with %1
  different perks, each with the same rank as your current perk. If you like neither option, you can keep
  your current perk." / "Do you want to spend %1 [dust] to reshape this perk?" / "Reshape perk selection",
  "Current perk", "Replace", "Please confirm that you want to replace your current perk."
- Clear: "Are you sure you want to clear this shaped perk? It will be reset to the original perk. You can
  modify and shape this perk again, but all current changes will be lost."
- Erros e rótulos: "Only %1 perks can be modified.", "Not enough dust available.", "You need to select a
  perk.", "Maximum rank has been reached.", "Effect at rank %1: %2", "Show all perk shaping options",
  "Perk Shaping Options", "You can only adjust your perks while in a protection zone.", "Mastery has not
  been achieved.", "Level %1 has not been unlocked yet."

## Já existente no cliente

`proficiency.otui` tem o botão "Modify" (desativado) e o campo de custo (250 fixo, `MODIFY_COST` em
`proficiency.lua`), e as imagens oficiais `icon_manipulation*.png`, `backdrop_manipulation_rank*.png` e
`backdrop_weaponmastery_manipulate_highlight.png` (a última entrou na tarefa do destaque, ver "Destaque e selo") estão em
`modules/game_proficiency/images` (desde 2026-12-12 os dois `backdrop_*` ficam em `data/images/proficiency`).

## Resultado da descompilação no Ghidra (até agora)

- `handleWeaponProficiencyMessage` (`FUN_140543cd0`) só guarda item, XP e a flag; **não** lê as listas de perks.
- A mensagem `GameserverMessageShapedPerkReshapeOffers` é protobuf no cliente oficial (o cliente converte o
  pacote binário em protobuf). `FUN_140543e50` percorre a lista (campo +0x20 = X, +0x24 = rank) e monta uma
  `std::variant` de perks; `FUN_1405440c0` só repassa um valor de 0x49 para um sinal.
- `TShapedPerkOptionsModel` expõe por opção: `perkName`, `imageSource`, `hasAugmentEffect`,
  `augmentEffectImageSource`, `augmentSpellName`, `augmentType`, `perkDescriptionRank0`,
  `perkDescriptionRank10`. Ou seja, o cliente calcula sozinho o efeito do rank 0 e do rank 10 de cada opção
  (provavelmente interpolando entre os dois).
- Não está em `assets/proficiencies-*.json` (só tem `AugmentType`) nem como texto no executável
  ("shaped"/"reshape" não aparecem fora dos nomes de classe/QML). A tabela X→perk e os valores por rank
  estão em código ou em dados do `.rdata` ainda não localizados; custos (dust/orbs) vêm dos textos `%1`,
  ou seja, provavelmente do servidor.
- Conclusão: sem a tabela, não dá para reproduzir os valores oficiais só pelo executável com o que foi lido.

## Tabela oficial de opções e custos (TibiaWiki, página de 11/07/2026)

Fonte: `D:\OT SERVER\TibiaWiki\Perk Shaping Options - Tibia Wiki - A Enciclopédia do Tibia.pdf`
(regras públicas; os números por rank ainda não foram conferidos no cliente oficial, só o rank 0 e o 10).

**Custos (dust)**
- Troca 1 (primeira modificação): 250; exige ao menos 1 nível de proficiência na arma.
- Troca 2 (segunda): 1.000; exige maestria (mastery) da arma. No máximo 2 perks modificados por arma.
- Reshape: 250. Clear: grátis, mas apaga todos os refines.
- Refine (rank N custa / acumulado): 1=125/125, 2=200/325, 3=275/600, 4=350/950, 5=425/1.375,
  6=500/1.875, 7=575/2.450, 8=650/3.100, 9=725/3.825, 10=800/4.625. Passo de +75 a partir do rank 2.
- Lunar Ascension Orb: leva o perk direto ao rank 10 (maximise).

**Opções para todas as vocações (rank 0 → rank 10)**
| Perk | Rank 0 | Rank 10 |
|---|---|---|
| Alpha Strike Extra Damage | +2% | +10% |
| Omega Strike Extra Damage | +0,5% | +2,5% |
| Armor Penetration | +4% | +10% |
| Auto-Attack Critical Extra Damage | +3% | +20% |
| Auto-Attack Critical Hit Chance | +0,5% | +2,5% |
| Bestiary Damage (21 classes) | +0,5% | +2,5% |
| Highest Combat Skill % Auto-Attack Damage | +2% | +10% |
| Highest Combat Skill % Spell Damage | +1% | +8% |
| Highest Combat Skill % Spell Healing | +2% | +10% |
| Life Gain on Hit | +2 | +12 |
| Life Gain on Kill | +10 | +50 |
| Mana Gain on Kill | +4 | +24 |
| Rune Critical Extra Damage | +2% | +15% |
| Rune Critical Hit Chance | +0,5% | +1,5% |

**Spell Augment (por magia, 5 opções cada)**: Base Damage +1% → +3% (Greater Flurry of Blows +1% → +5%);
Critical Extra Damage +5% → +20%; Critical Hit Chance +1% → +3%; Life Leech +1% → +12%; Mana Leech +1% → +6%.
Magias: Knight (Berserk, Executioner's Throw, Fierce Berserk, Front Sweep, Groundshaker, Shield Slam);
Paladin (Divine Barrage, Divine Caldera, Divine Grenade, Divine Missile, Ethereal Barrage, Strong Ethereal Spear);
Monk (Chained Penance, Flurry of Blows, Greater Flurry of Blows, Mystic Repulse, Sweeping Takedown,
Thousand Fist Blows); Sorcerer (Death Echo, Energy Wave, Great Death Beam, Great Energy Beam, Great Fire Wave,
Hell's Core); Druid (Forked Glacier, Forked Thorns, Ice Burst, Strong Ice Wave, Terra Burst, Terra Wave).

`ASSUMED(15.40)`: valores intermediários seguem interpolação linear entre rank 0 e 10 (o cliente calcula
só esses dois extremos nas descrições). Continua desconhecido o número X que o servidor manda para cada opção.

## O número X (resolvido no Ghidra)

Função `FUN_140f19a60` do `client.exe` 15.40: converte `X` (u16, 1 a 323) na opção de perk. Usa uma tabela de
bytes em `DAT_140f1ad50` e um `switch`. Valores fora dos intervalos abaixo são inválidos (cliente ignora).

**Opções de Spell Augment: X de 1 a 250** (25 grupos de 10, só os 6 primeiros de cada grupo valem)

    X = 1 + 50 * V + 10 * T + S        V = vocação (0..4), T = tipo (0..4), S = magia (0..5)

- T (tipo do augment, valor de `AugmentType` do JSON): 0 = 17 Critical Hit Chance, 1 = 16 Critical Extra Damage,
  2 = 2 Base Damage, 3 = 15 Mana Leech, 4 = 14 Life Leech.
- V e S (id de magia do JSON `SpellId` entre parênteses):
  - V0 Knight: Berserk (80), Fierce Berserk (105), Groundshaker (106), Front Sweep (59), Shield Slam (316), Executioner's Throw (261).
  - V1 Paladin: Divine Caldera (124), 302, 303, Divine Grenade (258), Strong Ethereal Spear (57), Divine Missile (122).
  - V2 Sorcerer: Energy Wave (13), Hell's Core (24), Great Fire Wave (240), Great Death Beam (260), 310, Great Energy Beam (23).
  - V3 Druid: Strong Ice Wave (43), Terra Wave (120), Terra Burst (263), Ice Burst (262), 317, 318.
  - V4 Monk: Greater Flurry of Blows (289), Chained Penance (288), Sweeping Takedown (294), Flurry of Blows (287), 301, Mystic Repulse (290).
- Conferência das magias com `assets/proficiencies-*.json` (armas que usam cada `SpellId`):
  - **Confirmados** pela arma: 301 = Thousand Fist Blows (Moonsilver 2H Fist, Monk), 310 = Death Echo
    (Moonsilver 1H Wand, Sorcerer), 316 = Shield Slam (Moonsilver 1H Axe/Club/Sword, Knight).
  - **Pares ainda incertos** (`ASSUMED(15.40)`): 302/303 = Ethereal Barrage / Divine Barrage (as duas só
    aparecem na Moonsilver 2H Bow; a ordem segue a dos ids do Canary 298/299, igual ao `const.lua`);
    317/318 = Forked Thorns / Forked Glacier (318 só aparece na Moonsilver 1H Rod; 317 não aparece em nenhuma
    arma). `const.lua` assume 318 = Forked Thorns. A busca na web não achou a página da Moonsilver Rod; o
    desempate vem do primeiro print da janela "Perk Shaping Options" do cliente oficial ou do planner de
    proficiências do tibia.com.

**Opções gerais**
- X 251 a 271: Bestiary Damage; classe = X - 250 (1 Amphibic, 2 Aquatic, 3 Bird, 4 Construct, 5 Demon, 6 Dragon,
  7 Elemental, 8 Fey, 9 Giant, 10 Human, 11 Humanoid, 12 Lycanthrope, 13 Magical, 14 Mammal, 15 Plant,
  16 Reptile, 17 Slime, 18 Undead, 19 Vermin, 20 Extra Dimensional, 21 Inkborn).
- X 281 Rune Critical Hit Chance; 282 Auto-Attack Critical Hit Chance; 283 Rune Critical Extra Damage;
  284 Auto-Attack Critical Extra Damage; 285 Life Gain on Hit; 286 Mana Gain on Kill; 287 Life Gain on Kill.
- X 291, 292, 293: Highest Combat Skill % Auto-Attack, Spell Damage, Spell Healing (ordem `ASSUMED(15.40)`,
  segue a ordem da wiki; no cliente o tipo interno é 33, 34, 35).
- X 321 Alpha Strike, 322 Omega Strike, 323 Armor Penetration (tipos internos 28, 29, 30).
- Conferência: 21 classes do Bestiary na wiki = 21 no cliente; 21 + 7 + 3 + 3 = 34 opções gerais, mais 150 de Spell Augment.

## Referência visual: janela Reshape (print do teaser SU26)

Fonte: https://www.tibialife.com.br/su26-teaser-05-atualizacao-de-proficiencia-de-armas/ (só referência de
layout; as imagens do cliente continuam vindo do `graphics_resources.rcc`).

- Janela "Reshape" com texto no topo: "Choose one of the three new perks to replace your current perk. To keep
  your current perk, close this dialog without selecting any of the options." (três opções, igual ao `%1`
  do texto oficial).
- Três cartões lado a lado. Cada um: título do perk (ex.: "Bestiary Damage"), ícone com moldura dourada e
  **selo redondo com o rank** no canto inferior esquerdo, caixa de descrição ("+1.30% damage against
  Amphibic"), botão "Replace" embaixo. Rodapé com botão "Cancel" à direita.
- Os números do print são de teaser e não batem entre si: Amphibic rank 2 = +1,30% (a interpolação linear
  0,5→2,5 daria +0,90%) e Dragon rank 4 = +0,50% (valor do rank 0); também mostra "Mana Gain on Hit +4"
  (a wiki só lista Mana Gain on Kill). Não usar esses valores; valem os da tabela da wiki até haver captura
  em jogo. Os ranks dos três cartões também diferem (2, 0 e 4), contra o texto "same rank as your current perk".

## Implementação no cliente (02/12/2026)

Arquivos: `src/client/{const.h,protocolgameparse.cpp,protocolgamesend.cpp,protocolgame.h,game.h,game.cpp,luafunctions.cpp}`,
`modules/gamelib/const.lua` e `modules/game_proficiency/{shaped_perks.lua,proficiency.lua,proficiency.otui,
proficiency_shape.otui,proficiency_reshape.otui,proficiency_data.lua,const.lua}`.

- `GameWeaponProficiencyShaping = 138` (`const.h` e `const.lua`), ligada para versão >= 1540 em
  `modules/game_features/features.lua` (o Canary já envia os pacotes, ver "Servidor Canary" abaixo). Com ela ligada:
  `0xC4` lê a lista `{level, pos, X, rank}` (callback `onWeaponProficiency` ganhou o 5º argumento) e `0xBB` deixa de
  ser Task Hunting e vira `onShapedPerkReshapeOffers(item, level, pos, {{X, rank}, ...})`.
- Envio: `g_game.sendWeaponProficiencyShaping(action, item, level, pos, option)`; ações 4 a 9 em `WeaponProficiency_t`.
- `shaped_perks.lua`: converte X em perk (fórmula acima), valores por rank (interpolação linear ASSUMED), custos.
- Janela principal: perk modificado substitui o original (ícone, tooltip, selo de rank); o botão "Modify" vale 250 ou
  1.000 de dust (segunda troca exige maestria) e vira "Shape" em perk já modificado, com o custo do próximo refine.
  "Shape" abre o diálogo Refine / Reshape / Maximise / Clear; o Reshape recebe o `0xBB` e abre o diálogo com 3 opções
  (a escolhida vai na ação 8, índice a partir de 0).
- Imagens novas (do `graphics_resources.rcc`): `backdrop_manipulation_rank*`, `icon_manipulation`,
  `icons-weaponmastery-gainExtraDamageSpells/HealingSpells` (2x com a linha cinza, igual às outras folhas).
- Não implementado: número de Lunar Ascension Orbs do Maximise (o cliente oficial mostra `%1`; aqui o texto não
  traz número e o servidor decide), saldo de orbs, bloqueio de zona de proteção (o servidor responde).

## Destaque e selo (2026-12-03)

- **Destaque do perk modificado:** `BonusIcon` ganhou `manipulateHighlight` (80x80) com a imagem oficial
  `backdrop_weaponmastery_manipulate_highlight.png`, que é uma tira de 27 quadros de 40x40 (1080x40). `proficiency.lua`
  anima o quadro a cada 60 ms (`setManipulateHighlight`, `tickManipulate`); o perk modificado e desbloqueado usa o
  destaque magenta no lugar do verde. A animação percorre os filhos do painel a cada quadro e **não guarda widget**:
  uma versão que guardava os widgets numa tabela fraca derrubou o cliente (heap corrompido, `0xC0000374`).
- **Selo de augment:** os ícones da janela principal já mostravam (`iconPerks`). Agora o cartão do Shape e do Reshape
  (`augment` em `ProficiencyPerkCard`) e as linhas da lista Options (`augment` em `ProficiencyOptionRow`) também, pelo
  mesmo `setAugmentSeal(widget, perk)`, que só aparece para Spell Augment (o recorte vem de `AugmentPerkIcons`).
- **Terra Burst (id 262):** os 5 Spell Augment de Druid do 4º feitiço (X=154, 164, 174, 184, 194) apareciam como
  "Unknown spell augment". `const.lua` ganhou `[262] = Terra Burst`. A folha `icons-9` não tem ícone do
  Terra Burst: usa `images/icons-9-terraburst.png` (+ `-off`), feito do ícone da TibiaWiki enviado pelo usuário (recorte
  interno 32x32 do ícone 38x38, ampliado 2x; cinza = luminância, igual ao `icons-9-off`). **Não é imagem oficial do rcc.**
  `SpellAugmentIcons` aceita o campo `source` para apontar outra imagem.
  **Trocado em 2026-12-05:** o Terra Burst usa agora a célula `832 192` da `icons-9`, feita do tile oficial 151 da
  folha de magias; os arquivos `icons-9-terraburst*.png` foram apagados (ver `docs/funcionalidades/mira-e-icones/roteiro.md`, Fase 5).
- **Conferência no oficial (2026-12-03):** a vocação de cada arma não está em `appearances.dat` nem no JSON de
  proficiências; continua derivada (`ASSUMED`). Greater Flurry of Blows 5% confirmado pela wiki. O id 263 só aparece no
  Soulhexer e o 262 em nenhuma arma oficial: o mapeamento Ice/Terra segue não provado.
- **Testes automatizados:** ver `docs/praticas/build-e-testes.md`.

## Ícone do bônus (2026-12-12)

Substitui o que esta página diz sobre `BonusIcon`, `iconPerks`, `setAugmentSeal`, `setManipulateHighlight`,
`setPerkHoverTint` e as folhas `icons-0` a `icons-9`. Fonte: QML do `TibiaProficiencyPerk` (`0x1c598c0`) e da janela
principal (`0x1cd2360`) do `client.exe` 15.40.

- O ícone é o componente `TibiaProficiencyPerk` nas quatro telas (árvore, Shape, Reshape, opções). `setPerkIcon(icone,
  perk)` põe imagem, selo e rank; `showPerkState(icone, escolhido)` põe os estados. Ver `docs/referencia/design-system.md`.
- Imagens: folhas oficiais de 32 px em `data/images/proficiency/`; magias pela folha de magias (`SpellInfo.clientId`);
  selos pela `icons-skillwheel-smallperks`. As folhas antigas tinham a mesma ordem (conferido célula a célula; as de magia
  eram o tile ampliado 2x, pixel a pixel). O cinza sai do shader. As 29 imagens antigas de
  `modules/game_proficiency/images` foram apagadas.
- Só o bônus escolhido brilha; o modificado que não está escolhido não brilha mais.
- **Cadeado e troca** (`canEditPerksForLevel`): nível completo que já tem bônus salvo no servidor só se troca dentro da
  zona de proteção; fora dela os ícones do nível mostram o cadeado e o clique só seleciona. Nível completo sem bônus salvo
  se escolhe em qualquer lugar. O cadeado acompanha `onStatesChange` com a janela aberta.
- Clicar no bônus já escolhido não faz nada (antes desfazia a escolha ainda não aplicada; para isso existe o Reset).
- Diferença que resta: o QML separa nome e efeito da dica com uma linha em branco (`%1\n\n%2`); aqui seguem juntos,
  como nos prints conferidos em 2026-12-03.
- Testado offline (capturas das quatro telas e suíte `proficiency`, 25 testes). Não testado em jogo.

## Ajustes depois do teste em jogo (2026-12-03)

- **Dust no Shape:** `updateDustFields` (ligado a `onResourcesBalanceChange`) também chama `refreshShapeDialog` quando o
  Shape está aberto; o saldo e as cores dos custos acompanham o dust recebido.
- **Lista de armas:** `refreshItemList(keepScroll)`. As atualizações vindas do servidor (clique numa arma, experiência)
  mantêm a rolagem; filtro, busca e categoria continuam voltando ao topo.
- **Hover:** perk bloqueado ou não escolhido mostra um pouco de cor sob o mouse (`setPerkHoverTint`: o ícone cinza fica
  a 45% de opacidade sobre o colorido, o selo de augment idem).
- **Tooltip do perk:** nome e efeito em linhas seguidas, sem linha em branco entre eles (prints oficiais).
- **Reset:** sem janela de confirmação; só limpa a seleção na tela (`pendingReset`); nada vai ao servidor até Apply ou Ok, que
  então enviam as listas vazias (e avisam sobre os perks modificados que serão perdidos). Antes o Reset enviava na hora.
  Enquanto o Reset está pendente, o botão Reset fica desativado e Apply/Ok ativos; Close sem aplicar descarta.
- **Tooltips dos (i):** o do Modify (`modifyHelp`) explica as 2 modificações, o Refine e a restauração (texto dos prints
  oficiais, com português). O da arma (`itemHelp`) é o texto de "look" do item: `WeaponProficiency:updateItemHelp` pede ao
  servidor a inspeção `INSPECT_CYCLOPEDIA` do item (a mesma da Cyclopedia), `onParseItemDetail` monta nome, linhas
  `Chave: valor` e `Classification` e guarda por item. Até a resposta chegar mostra só o nome.
  O nome ganha o artigo (a/an) e `Classification` só é acrescentada se o servidor não mandou. A resposta do servidor também
  chega ao módulo Inspect, que abriria a janela de inspeção: `isItemTooltipReply` (proficiency.lua) a reconhece e
  `game_inspect/inspect.lua` a ignora.
- **Custo do limite de dust:** 25 + 1 por estágio comprado (`25 + (limite - 100) / 20`), no servidor e em `game_forge.lua`.


**Testado:** compilação (`tools\build_local.cmd`, exe instalado em `otclient.exe`, backup em
`backup-exe/2026-12-02-before-shaping-1540`); offline com jogador e pacotes **simulados** (`zz_tmp_shot`): perk modificado
na janela (X=1 rank 3 → "+1.6% critical hit chance for Berserk"), botão Modify/Shape e preços (250, 350, 1.000),
diálogos Shape e Reshape (capturas), confirmações, ações enviadas (5 refine, 8 com opção 1, 4 shape com level/pos
0-indexados), binding `sendWeaponProficiencyShaping` e feature 138 no exe novo. **Não testado:** leitura real dos bytes
do `0xC4`/`0xBB` pelo C++ (só compila), nenhum servidor real, comportamento em jogo.

## Evidência de um vídeo do cliente oficial (prints enviados pelo usuário)

Fonte: https://www.facebook.com/reel/960347507039171 (prints; só referência, nenhuma imagem foi usada).

- **Shape**: painel esquerdo com título do perk, ícone com selo de rank e descrição; painel direito com Refine (125 no
  rank 0), Maximise (custo **1** Lunar Ascension Orb, desativado sem orbs), Reshape (250), Clear, e no rodapé saldo de dust
  (`8,500/4,600`), saldo de orbs e Close. Implementado assim, sem o saldo de orbs (o id do recurso não é conhecido).
- **Reshape**: confirmação "Reshape?" / "Do you want to spend 250 [dust] to reshape this perk?" Yes/No; ao clicar em
  Replace, outra confirmação "Please confirm that you want to replace your current perk." (implementada).
- **Perk Shaping Options**: lista com busca (Perk / Effect at Rank 0 / Effect at Rank 10); Bestiary 0,50% → 2,50%
  confere com a wiki (implementada, 184 linhas).
- **Valores que contradizem a interpolação linear** (suposição `ASSUMED(15.40)` a revisar): Mana Leech de Energy Wave no
  rank 4 aparece como +3,8% (linear daria +3,0%); "Skill Percentage Spell Damage" aparece como "+13,00% of your Fist
  Fighting as extra damage for your spells" no rank 2, ou seja, o texto usa o nome da habilidade mais alta do jogador e o
  valor passa dos 8% da wiki. Os ranks dos 3 cartões do Reshape diferem entre si (0, 4, 2), apesar do texto oficial.

## Refinamento visual dos diálogos (02/12/2026)

Os três diálogos (`proficiency_shape.otui`, `proficiency_reshape.otui`, `proficiency_options.otui`) foram refeitos a partir dos
prints do cliente oficial, com `NewMainWindow`, `TitledBox` (card), `SunkenBox`, `RaisedBox`, `HorizontalSeparator`,
`TextQtEdit` e `VerticalQtScrollBar`:

- **Card do perk** (`ProficiencyPerkCard`, filho de `TitledBox`, 200x298 no Reshape): moldura dourada oficial
  `border-weaponmasterytreeicons-active` ampliada 2x (76px, `image-smooth: false`), ícone de 64px dentro, selo
  `backdrop_manipulation_rank` em 32px (10px à esquerda e 11px abaixo da moldura), efeito numa caixa afundada escura.
- **Reshape** (652x476): texto, separador, três cards com 10px de intervalo, botão Replace da largura do card **abaixo** de
  cada um, separador e Cancel (medido no print de 653x476). O "Show all options" saiu daqui (o print não tem).
- **Shape** (500x363, escala ~0,65 do print do vídeo): card à esquerda; painel à direita com botão de lista (ícone oficial
  `icon-info-list`), Refine / Maximise / Reshape / Clear com campos de preço e o "(i)" com a explicação oficial; separador,
  saldo de dust, saldo de orbes (`icon_lunar_ascension_orb_currency`, contado no inventário pelo item 53695) e Close.
- **Sem sobreposição**: abrir Reshape ou a lista de opções esconde o Shape e ele volta ao fechar (`hideDialogForChild` /
  `showDialogAgain`); o Reshape nunca fica sobre a lista.
- Imagens oficiais novas copiadas do `graphics_resources.rcc` para `data/images/icons/`: `icon-info-list.png`,
  `icon_lunar_ascension_orb_currency.png`. `icons-0.png` ganhou os 3 últimos ícones da folha oficial (Alpha Strike,
  Omega Strike, Armor Penetration); a versão cinza deles é uma aproximação (o filtro original não foi reproduzido).
- **Bigorna do Shape**: é `proficiency/icon_forge.png` do rcc (20x20) ampliada 2x, copiada para `modules/game_proficiency/images/`.
- **Lista "Perk Shaping Options"** (646x660, escala ~0,6 do print oficial): campo de busca com botão de limpar, linha de
  cabeçalho e tabela de linhas de 138px (desde 2026-12-12, 119px, a conta do QML) (nome sobre a moldura dourada do ícone; células "Effect at Rank 0/10" com linhas de grade; cores medidas no print oficial: coluna Perk `#484848` (igual ao fundo da janela), células de efeito e cabeçalho `#363636`, linhas de grade escuras `#2d2d2d`, texto `#c0c0c0`).
- **Sem sobreposição**: ao abrir Shape, Reshape ou Options, a janela principal da proficiência e a janela que pediu saem de cena (`hide`) e voltam ao fechar (`syncMainWindow`, `hideDialogForChild`). A caixa de confirmação (`confirm`) também esconde tudo o que estiver visível e devolve ao fechar (`coveredByConfirm`).
- **Diferenças que restam**: a escala do Shape é estimada, pois o print é um quadro de vídeo reduzido; a fonte dos botões grandes é
  `Verdana Bold-11px`, a dos pequenos (Cancel, Close) `cipsoftFont`.
- **Testado**: offline com jogador e pacotes simulados (capturas dos três diálogos, ordem de abertura e fechamento sem
  sobreposição). Falta conferir em jogo.

## Servidor Canary (02/12/2026)

Arquivos alterados em `D:\OT SERVER\CANARY SERVER\canary-main\src` (originais em
`D:\OT SERVER\backup\weapon-proficiency-shaping-2026-12-02`): `enums/weapon_proficiency.hpp`,
`creatures/players/components/weapon_proficiency.{hpp,cpp}`, `server/network/protocol/protocolgame.{hpp,cpp}`.

- **Dados**: `WeaponProficiencyData::shaped` = `{level, index, option X, rank}`, gravado no KV junto da maestria
  (`"shaped"`). `collectValidSelectedPerks` troca o perk original pelo da opção X no rank; `normalizeStoredState` e a ação 3
  (aplicar) apagam modificações de perks que deixaram de ser os escolhidos.
- **Tabela X**: `describeShapedOption` (mesma fórmula do cliente). Ids de magia do Canary: Shield Slam 300 (oficial 316),
  Death Echo 301 (310), Thousand Fist Blows 302 (301), Ethereal/Divine Barrage 298/299 (302/303), Forked Glacier/Thorns
  304/303 (317/318). Novos tipos `HIGHEST_SKILL_SPELL_DAMAGE/HEALING` (34/35) para os perks 292/293.
- **Pacotes**: `0xC4` ganhou, para cliente >= 1540, a lista `u8 n {level, pos, u16 X, rank}`; `0xBB` =
  `sendShapedPerkReshapeOffers` (`u16 item, u8 level, u8 pos, u8 n {u16 X, u8 rank}`). Ações 4 a 9 de `0xB3` são lidas e executadas.
- **Regras**: Shape 250 / 1.000 de dust (o segundo exige maestria; máximo 2 por arma), Refine 125 a 800 por rank, Reshape 250 de dust
  com 3 opções distintas no rank do perk atual, Clear grátis, Maximise consome 1 item "lunar ascension orb" (id 53695, vem do
  `appearances.dat`; `ASSUMED(15.40)`: o orbe é item do inventário). O Shape sorteia a opção no rank 0 (`ASSUMED(15.40)`).
  Opções de Spell Augment só para a vocação da arma; as demais valem para qualquer arma (`ASSUMED(15.40)`).

**Testado:** só compilação do servidor (ver relatório da tarefa); nenhum teste em jogo.

## Correções da análise completa (02/12/2026)

- **Reset** (`0xB3` ação 2) agora também chama `dropUnselectedShapedPerks`: antes, perks modificados órfãos ocupavam os 2 slots,
  encareciam o segundo Shape e voltavam se o mesmo perk fosse escolhido de novo.
- **Zona de proteção**: Shape, Refine, Maximise, Reshape, Select e Clear só valem em protection zone
  ("You can only adjust your perks while in a protection zone."). O servidor confere em `canShapeSlot`/`clearShapedPerk`; o cliente
  avisa antes de enviar (estado `PlayerStates.Pz`).
- **`0xBB`**: no 15.40 é a oferta do Reshape; o servidor não manda mais Task Hunting (`sendTaskHuntingData`) para cliente >= 1540.
- **Limite de dust da Forge** (`ASSUMED(15.40)`): +20 por upgrade (regra pública), `forgeDustLimitStep = 20` e `forgeMaxDust = 4600`
  no `config.lua` (estimativa; use 1 e 325 para o comportamento antigo). Sem isso o Shape (250) e os refines (até 800) eram
  impossíveis com o limite de 100 a 325. O cliente mostra "to limite + 20" em `game_forge.lua` para >= 1540.
- **Lunar Ascension Orb** (wiki, print do usuário em 03/12/2026): é **item** (empilhável, 10,00 oz, negociável no Market,
  versão 15.30, "pode ser dropado por devoted radiants"); o id 53695 de `appearances.dat` está certo. O Canary ganhou a entrada em
  `items.xml` (`valuables`, peso 1000). Ainda não existe fonte no jogo: os monstros "devoted radiant" não estão nos dados do servidor
  (só o GOD cria o item com `/i`). O cliente não bloqueia mais o Maximise pela contagem local (ela só enxerga itens equipados e em
  containers abertos); o servidor decide.
- **Opções por vocação** (03/12/2026): 343 das 667 armas não trazem `vocation` no `items.xml`, então só recebiam as 34 opções gerais.
  O servidor agora usa, em ordem: o `vocation` do item (as 33 armas de Monk trazem "Exalted Monk"), as magias de Spell Augment da
  própria proficiência da arma e, por último, o tipo da arma (`ASSUMED(15.40)`: espada/machado/clava Knight, distância Paladin, wand
  Sorcerer e Druid, punho Monk).
- **Avisos de perdas**: Reset e Apply (e OK) pedem confirmação quando a mudança apaga perks modificados e os refinamentos; o checador de
  zona de proteção do cliente não bloqueia quando há 9 ou mais ícones de estado (o ícone Pz pode ficar de fora).
- **Português**: 27 textos novos em `data/locales/pt.lua`.
- **Limite de dust exibido** (03/12/2026): o "250/100" vinha de `modules.game_forge.ForgeController.conversion.dustMax`, que ficava no padrão 100. A
  proficiência agora guarda o limite sozinha (`WeaponProficiency.dustLimit`), ouvindo `forgeData` (0x86, `maxDustLevel`) e `onOpenForge`
  (`dustLevel`), e registra no log `[proficiency] dust limit ...`. O banco do GOD tem `forge_dust_level = 250`, então o servidor envia 250.
- **Ainda em aberto**: fonte do orbe (monstro ou loja), valores por rank, pares 302/303 e 317/318, sorteio no rank 0, e o teste em
  jogo de Refine, Maximise, Reshape, Clear, relogin e combate. O Reshape cobra os 250 de dust ao pedir as ofertas (não confirmado
  como no oficial).

## Próximos passos possíveis

1. Conferir em jogo (servidor e cliente novos): Shape, Refine, Maximise, Reshape e Clear, persistência após relogar e o efeito
   no combate; ordem dos pares de magias incertos (302/303, 317/318); valores por rank; se o orbe existe como item no servidor.
