---
tipo: projeto
status: vivo
area: ambiente
versao: "15.40"
---

# Ambiente local

Como está montada a máquina de desenvolvimento deste projeto: pastas, servidor, build e regras de troca de executável. Estado conferido em **2026-12-08**. Isto muda: confirme antes de confiar.

Notas de implementação de cada sistema ficam em `docs/funcionalidades/<sistema>/implementacao.md`; o que falta fazer está em `docs/projeto/pendencias-1540.md`; o histórico de alterações do servidor está em `docs/projeto/historico-canary.md`.

## Estado atual (2026-12-08)

- Cliente: `D:\OT SERVER\CLIENTES\otclient`, branch `main`; `origin` é o fork do usuário (`lucasgiovannibr/otclient`) e `upstream` o oficial. Commits e push só quando o usuário pede. `graphics_resources.rcc/` fica só local.
- Versão: o cliente fala **só 15.40**, fixada em `modules/gamelib/game.lua` (ver `docs/referencia/versao-unica.md`). Não há seletor de versão; um campo `protocol` em `Servers_init` é ignorado.
- Servidor: Canary em `D:\OT SERVER\meu-server\canary\canary-main` (a pasta antiga `D:\OT SERVER\CANARY SERVER\canary-main` não existe mais; docs com data anterior a 2026-12-08 ainda citam a antiga), `CLIENT_VERSION = 1540` (`src/core.hpp`), compilado **neste computador** (seção "Compilar o servidor Canary"). Login por `http://127.0.0.1:8000/api/login` (site em `D:\OT SERVER\WEBSITE`), porta do jogo 7175 (`init.lua`). Entrar com **1540**.
- Assets: `data/things/` tem `1525` e `1540`; `data/sounds/` tem `1525` e `1540`.
- Backups de executável: `backup-exe/<data>-<motivo>/` no cliente e no `canary-main`. Ao abrir, o cliente apaga outros `otclient*.exe` da mesma pasta, mantendo o mais novo (`ResourceManager::launchCorrect`).
- `bin/` contém extras do pacote oficial.

## Regras para trocar executável

1. Feche o servidor (ou o cliente) antes de copiar.
2. Guarde o executável atual (e o `.pdb`) em `backup-exe/<data>-<motivo>/`.
3. Confira a versão de protocolo do que está entrando (1540).
4. Quando uma mudança de protocolo toca os dois lados, instale `canary.exe` e `otclient.exe` **juntos**.
5. Ao trocar arquivos do servidor, guarde os originais em `D:\OT SERVER\backup\<assunto>-<data>\`.

## Compilar o cliente (funcionando desde 2026-11-25)

Compilar:

```powershell
& "D:\OT SERVER\CLIENTES\otclient\tools\build_local.cmd"
```

A saída é `D:\OT SERVER\CLIENTES\otclient-build\bin\otclient.exe`. Para usar na raiz, fazer backup do atual e copiar `otclient.exe` e `otclient.pdb`.

- Visual Studio 2026 (18.12, MSVC 14.52) com ATL e idioma inglês.
- `D:\vcpkg` fixado no commit `builtin-baseline` do `vcpkg.json`. Com o vcpkg mais novo, a biblioteca `angle` falha (Python 3.15). Ao atualizar o baseline, fazer `git checkout` do novo commit e `bootstrap-vcpkg.bat`.
- Build em `D:\OT SERVER\CLIENTES\otclient-build` (escolha do usuário; compilou apesar dos espaços no caminho, com as bibliotecas vindo do cache do vcpkg). O projeto exige que `vcpkg_installed` fique dentro da pasta de build. Recompilar as bibliotecas do zero nesse caminho não foi testado.
- `VCPKG_ROOT` não está gravado no sistema; o script define.
- Primeira compilação das bibliotecas: 23 min.
- O executável novo abriu e fechou sem erros no log. O usuário entrou no jogo e confirmou os cursores animando (2026-11-25).

## Compilar o servidor Canary neste computador

Testado em 2026-12-01: o Canary compila localmente, sem GitHub Actions. Ferramentas: Visual Studio 2026 Community (já traz MSVC 14.52, CMake e Ninja) e vcpkg completo em `D:\vcpkg` (não precisa de `VCPKG_ROOT` permanente: o script define só para a sessão).

Código-fonte: o `src` da pasta do servidor. Ela tem git (`origin` = fork, `main` de 2026-11-05), mas o `git status` acusa milhares de arquivos só por fim de linha; commits vão pelo clone `D:\canary-fork\canary` (branch `container-sort`), que deve ficar igual nos arquivos mudados.

1. Rode `D:\canary-build-compilar.cmd` (corrigido em 2026-12-08 para a pasta nova) (ou, no `src` da pasta do servidor, em um terminal com `vcvars64.bat`, `VCPKG_ROOT=D:\vcpkg`, `cmake --preset windows-release -B D:\canary-build -DTOGGLE_BIN_FOLDER=ON` e `cmake --build D:\canary-build --config RelWithDebInfo`).
2. A 1ª vez baixa e compila as dependências (30 a 60 min); as seguintes só recompilam o que mudou.
3. O resultado fica em `D:\canary-build\bin\canary.exe`. **Sem `-DTOGGLE_BIN_FOLDER=ON` o CMake grava o `canary.exe` na pasta do servidor** e falha se o servidor estiver rodando (LNK1104).
4. Para usar: feche o servidor e copie o `canary.exe` (e o `.pdb`) para `D:\OT SERVER\meu-server\canary\canary-main`. Guarde o antigo em `backup-exe`.
5. O cache de `D:\canary-build` era da pasta antiga; em 2026-12-08 foi renomeado para `CMakeCache.txt.pasta-antiga`, então a próxima build reconfigura e recompila o servidor inteiro.

Espaço usado: `D:\canary-build` ~2,2 GB e `D:\vcpkg` ~3 GB. Para liberar, apague `D:\canary-build` (regenerável). `D:\canary-build-fork`, uma build avulsa do clone do fork, foi apagada em 2026-12-08.

## Imagens da loja

As imagens estão em `D:\OT SERVER\WEBSITE\public\images\store`, servidas na porta 8000. O `coinImagesURL` do Canary deve ser `http://127.0.0.1:8000/images/store/`, **não** `localhost`: o `php artisan serve` escuta só em IPv4, o cliente tenta `::1` primeiro e isso consome o timeout de 2 s ("Cannot connect ... Cancelled" no `otclient.log`). Trocado no `config.lua` em 2026-11-29 (valor atual do `config.lua` em 2026-12-06; vale após reiniciar o servidor).

## Painel inferior do login (observado em 2026-11-28)

Criação de conta e de personagem pelo cliente: `Services.createAccount` = `http://127.0.0.1:8000/api/accountcreation`
(`AccountCreationController` do site, desde 2026-12-07; detalhes em `docs/funcionalidades/login-e-conta/analise.md`).

Store Mount, Event Schedule e Boosted vêm de `Services.status` (`init.lua`), hoje `http://127.0.0.1:8000/api/login`, atendido por `D:\OT SERVER\WEBSITE` (`ClientLoginController`).

- Corrigido no site em 2026-11-28: a resposta agora leva `Content-Length` (sem ele o `HTTP.post` falhava com `Cannot read http body`) e o corpo JSON é lido mesmo rotulado como formulário (sem isso vinha `UNSUPPORTED_REQUEST_TYPE`).
- Boosted na abertura: `entergame.lua` (`preloadAssets`) carrega os assets da versão mostrada na tela de login, se estiverem instalados; sem eles não há aviso e o download fica para o login. Testado em 2026-11-28 com duas entradas em `Servers_init` e 1511 salva: criatura e boss apareceram. Com uma entrada só (`setUniqueServer`) não foi testado. Hoje o cliente tem só a versão 1540 (`data/things/1540` existe) e a entrada local não declara protocolo.
- Janela da esquerda (Random Hint, Store Mount etc.): como o cliente oficial, que baixa `hints.json` e sorteia um item (não existe `showoff` no original). Endereço em `Services.hints` (`init.lua`); `bottommenu.lua` (`refreshHint`) baixa na abertura e a cada volta à tela de login, e usa a última lista se o download falhar.
- Formato: `[{title, richText, displayAfter?, displayUntil?}]`; `richText` é uma tabela HTML com `<img>` e texto. As datas em segundos Unix são escolha nossa (o formato oficial das datas não foi confirmado). Texto UTF-8 é convertido para Latin-1.
- Site: `GET /hints.json` (`HintsController`) usa as notícias `type = hint` (`title`, `summary`, `image`, `published_at`, `expires_at`). Em 2026-11-28 a migração de `expires_at` foi aplicada e o banco local recebeu 116 dicas do `rocketaac` (`app/Controller/Api/Hints.php`), com 35 imagens em `public/images/hints/`. Para repetir: `php artisan hints:import` (lê `database/data/hints.json`, não duplica). São textos do jogo oficial: alguns citam CipSoft e Tibia.
- O `events.json` devolvido tinha eventos de 2024, então Active e Upcoming ficam vazios.
- Janela Event Schedule (780x566): usa o `TibiaCalendar` (regras em `docs/referencia/design-system.md`); `bottommenu.lua` ordena os eventos e monta os dados de cada dia. Navega de 1 mês atrás até 11 à frente. Testada com eventos simulados. O oficial lê `markertype` (0 sazonal, 1 recompensa); o nosso site ainda manda `isseasonal`, que o cliente trata como `markertype` 0: esses eventos aparecem só como ícone. Server save do login: 10:00 de Berlim (06:00 de Brasília no inverno europeu, 05:00 no verão), confirmado no `client.exe`.

## Perguntas em aberto

- Quais plataformas serão distribuídas? (a pergunta sobre versões de cliente foi decidida em 2026-12-05: só a atual, ver `docs/referencia/versao-unica.md`).
- O servidor salvo no `config.otml` sobrepõe o `init.lua` quando há mais de uma entrada em `Servers_init`: a tela de login mostra o salvo.
