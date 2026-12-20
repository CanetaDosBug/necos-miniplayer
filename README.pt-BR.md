# Neco's Miniplayer 🐱🎵

**Um mini player de música flutuante que fica com a cara que você quiser** — fofo, futurista,
minimalista, pixel art, com os seus GIFs, com CSS do [uiverse.io](https://uiverse.io)… — e que
você compartilha com qualquer pessoa num único arquivo `.neco`.

[English](README.md)

![Quatro dos players prontos, mexendo com a música](docs/demo.gif)

## Destaques

- **Funciona com o que você já escuta.** Spotify, YouTube, YouTube Music, Spotify Web e
  SoundCloud no navegador, VLC, Rhythmbox, Elisa, Windows Media Player… No Linux ele fala MPRIS;
  no Windows lê os mesmos controles de mídia do painel de volume. Ele acha sozinho o que está
  tocando.
- **Flutuante de verdade, sem atrapalhar.** Fica por cima das janelas, mas jogos e vídeos em
  tela cheia ficam por cima dele. Arraste pra qualquer lugar, **até pra outro monitor**; ele
  encaixa nas bordas da tela. Clique atravessando, trava, tamanho e opacidade a um clique.
- **Fora do caminho até você querer.** Os botões da janela (encolher numa **bolhinha**,
  esconder, menu, redimensionar) ficam escondidos pra não quebrar o visual: **clique duas vezes**
  no player pra ver. Ou esconda com um clique no ícone da bandeja ou com o atalho global
  **Ctrl+Alt+M**. Por padrão ele só aparece enquanto tem música tocando ou pausada.
- **Chega de vídeo roubando o lugar da música.** Um TikTok ou vídeo do YouTube em outra aba não
  substitui a música que você pausou: escolha por app **sempre**, **só música** ou **nunca**
  (veja [Fontes de música](#fontes-de-música)).
- **Volume só do app de música.** A rodinha do mouse no player e os botões e controles de volume
  mudam o volume do Spotify (ou do navegador), não o do sistema todo.
- **Curtidas de qualquer app.** Um botão ♥ salva a música nas suas **Músicas curtidas**, venha de
  onde vier; depois é só abrir no Spotify, YouTube Music ou YouTube, ou exportar um `.csv`.
  Com a [extensão do navegador](#extensão-do-navegador), o ♥, o aleatório e o repetir também
  funcionam no **Spotify Web, YouTube Music, YouTube e SoundCloud**, curtindo a música na conta
  em que você já entrou lá, e esses sites ganham as cores do seu player.
- **Pra cantar junto.** Um elemento **Letra** rola pela letra sincronizada da música,
  acendendo as palavras conforme são cantadas (da biblioteca livre
  [LRCLIB](https://lrclib.net); fica desligado até você ligar, veja [Letras](#letras)).
- **Cores que acompanham o álbum.** Ligue **Tingir com as cores do álbum** num player e todas as
  cores dele puxam pra cor da capa, música após música. E os players podem **trocar sozinhos**:
  um pro Spotify, outro pro navegador, um mais calminho à noite.
- **Pra quem faz live.** Arquivos `now-playing.txt` / `now-playing.json` opcionais pra uma
  [fonte de texto do OBS](#transmissões-obs).
- **Reage ao som de verdade.** Escuta o que sai das caixas de som (PipeWire/PulseAudio, WASAPI
  loopback) e separa graves, médios, agudos e batidas. Visualizadores de espectro, uma orbe que
  solta ondas a cada batida, formas que **mudam de formato na batida**, lava que derrete com a
  música, e *qualquer* elemento pode dançar.
- **Toda troca vira um showzinho.** Uma música nova pode chegar com 20 efeitos (um reflexo de
  vidro, uma falha digital, uma explosão de brilhos, uma gelatina, pixels grandes…), os títulos
  trocam com 14 transições (máquina de escrever, decodificar, letras em onda, virar, desfoque…),
  as capas com 9, e os botões têm efeitos de clique e animações próprias. Intensidade, duração e
  cor são escolha sua, e o **Testar troca de música** do editor mostra tudo enquanto você cria. Prefere
  tudo mais parado? **Reduzir movimento** (Configurações → Geral, já vem ligado se a sua área de
  trabalho desliga as animações) pula esses efeitos e deixa os enfeites parados.
- **61 modelos caprichados**, deitados, **quadrados e em pé**: fofos, futuristas, minimalistas,
  **sete pra cantar junto** (um **Cartão de Letra**, uma **TV de karaokê** com a letra branca e
  azul ficando amarela, **legendas de filme** pra parte de baixo da tela, um **caderno** com a
  letra nas linhas e marca-texto rosa, o **Neco cantando** num balão de quadrinho, um **letreiro
  de ônibus** e uma **fita de ticker** pra borda da tela), e uma leva direto dos anos 2000: vidro e brilho **Frutiger Aero**, uma janela do fim dos anos
  90, uma janela brilhante do começo dos 2000, um fichário transparente, um som com LCD, um
  **MP3 de bolso** com direcional em cruz, um **CD portátil**, um player **cromado Y2K** maximalista, a
  música de um perfil cheio de glitter e uma página **webcore** com contador de visitas. Os
  modelos com foto usam fotos reais de domínio público (cerejeiras, o mar por uma escotilha, uma
  rua de neon, um lago ao entardecer…), e 14 fontes vêm junto.
- **Um editor visual de verdade** pra criar o seu, com o player no tamanho real sobre um tapete
  de corte com réguas em pixels: camadas, encaixe magnético,
  desfazer/refazer, copiar/colar, prévia ao vivo na tela, arrastar e soltar imagens, GIFs, SVGs
  e fontes, arredondamento de cada canto e **vidro e profundidade em qualquer forma** (brilho de
  vidro, bordas 3D suaves ou clássicas, em relevo ou afundadas, brilho interno), com sombras que
  você suaviza e move pra onde quiser. Ctrl + rodinha dá zoom onde está o mouse, o botão do meio
  (ou Espaço + arrastar) move o canvas, e as bordas dele se arrastam pra mudar o tamanho. Atalhos
  de teclado pra tudo (aperte **F1**). Marque os favoritos com estrela pra tê-los a um clique no
  menu do player.
- **Do tamanho que você quiser.** O player pode ter tamanho fixo, crescer inteiro como um zoom
  ou redimensionar livre com um layout que se adapta (como as restrições do Figma). Arraste a
  alça do canto ou use Ctrl + rodinha do mouse. Como numa janela de verdade, molduras e barras de
  título mantêm os cantos e os botões mantêm o tamanho: só o que está dentro se adapta.
- **Leve.** As animações pausam quando a música pausa, o áudio só é capturado quando o player
  precisa, e o motor de HTML só carrega se um player usar.
- **Nítido em qualquer lugar.** Textos e formas ficam nítidos em qualquer tamanho, zoom e escala
  de tela (inclusive escalas fracionadas, tipo 110%).
- Em inglês e português do Brasil (troque em Configurações → Idioma).

## Players prontos

![Os 61 modelos prontos](docs/templates.png)

| Players | Editor |
|---|---|
| ![Galeria](docs/pt-BR/gallery.png) | ![Editor](docs/pt-BR/editor.png) |

| Adicionar elementos | Atalhos de teclado (F1) |
|---|---|
| ![Adicionar elemento](docs/pt-BR/add-element.png) | ![Atalhos](docs/pt-BR/shortcuts.png) |

| Fontes de música | Músicas curtidas |
|---|---|
| ![Fontes de música](docs/pt-BR/sources.png) | ![Músicas curtidas](docs/pt-BR/liked.png) |

## Instalar

### Windows 10 / 11

Baixe o **`NecosMiniplayer-<versão>-Setup.exe`** na página de
[Releases](https://github.com/CanetaDosBug/necos-miniplayer/releases) e execute (não precisa de
administrador). Também tem uma versão portátil em `.zip`.

### Arch Linux, CachyOS, Manjaro, EndeavourOS

```bash
git clone https://github.com/CanetaDosBug/necos-miniplayer.git
cd necos-miniplayer/packaging/arch
makepkg -si
```

### Qualquer Linux, pelo código-fonte

Precisa de CMake ≥ 3.21, um compilador C++17 e Qt ≥ 6.8 (Base, Declarative, SVG, ShaderTools,
Tools, Wayland). Opcionais, mas recomendados: `libpulse` (visuais que reagem ao som),
`layer-shell-qt` (sempre por cima no Wayland), `kglobalaccel` (atalho global no KDE),
`kwindowsystem` (vidro fosco no KDE), `qt6-websockets` (a [extensão do
navegador](#extensão-do-navegador)) e `qt6-webengine` (o elemento HTML/CSS).

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
sudo cmake --install build
```

## Como usar

| No player flutuante | |
|---|---|
| Arrastar | Move (pra qualquer monitor). Encaixa nas bordas da tela. |
| Clique duplo | Mostra os botões da janela: **encolher numa bolha**, **esconder**, **menu** e a alça de redimensionar |
| Clique direito | Menu: players favoritos, monitor, fonte da música, músicas curtidas, travar, clique atravessando… |
| Clique do meio | Tocar / pausar |
| Rodinha do mouse | Volume do app de música (o do sistema, se não der pra achar o app) |
| Ctrl + rodinha do mouse | Aumenta ou diminui o player |
| Rodinha numa barra de progresso | Avança ou volta 5 segundos |

O menu também tem **Esta música** (copiar o nome, ou procurar no Spotify, YouTube Music ou
YouTube) e um **timer pra dormir** que pausa a música em 15, 30, 60 ou 90 minutos (um player pode
ter um botão de lua pra isso também).

Os botões da janela também podem aparecer com o mouse em cima, nunca, ou ficar a critério de cada
player (alguns têm os próprios, como o [_] [≡] [x] do Terminal): Configurações → Player
flutuante.

**Pra trazer de volta** depois de esconder: clique no ícone da bandeja, aperte **Ctrl+Alt+M**
(dá pra trocar nas Configurações) ou rode `necos-miniplayer --toggle`. Um clique na bolha abre o
player de novo.

## Fontes de música

O navegador toca muito mais que música. Em Configurações → **Música** aparece cada app
que já tocou alguma coisa, com uma regra pra cada um:

- **Sempre**: apps de música (Spotify, VLC, Rhythmbox, Elisa…) começam aqui.
- **Só música**: navegadores começam aqui. Músicas que vêm com informação de álbum (YouTube
  Music, Spotify Web, SoundCloud…) aparecem; vídeos (YouTube, TikTok, Instagram…) não, então
  nunca tomam o lugar da música que você pausou.
- **Nunca**: o app é ignorado.

O navegador tem um único controle de mídia pra todas as abas: se um vídeo começar no mesmo
navegador da sua música pausada, o player continua mostrando a música em vez de sumir.

## Extensão do navegador

O navegador conta pro sistema o que está tocando, mas guarda **o aleatório, o repetir e o botão
de curtir** só pra ele: de fora, ninguém consegue apertar. A extensão (em [`extension/`](extension))
roda dentro da aba do site de música e aperta os botões do próprio site quando você aperta os do
player, com a conta em que você já entrou lá. Sem login, sem token, nada pra autorizar: você
aperta ♥ no player e a música é curtida no Spotify. Ela também pinta o Spotify e o YouTube Music
com as cores, os cantos e a fonte do player que você usa (seguindo as cores do álbum quando o
player segue); a janelinha da extensão desliga isso.

**Cada aba é uma fonte própria**: com o Spotify e o YouTube Music abertos no mesmo navegador, o
menu do player (clique direito → Fonte da música) e Configurações → Música mostram “Spotify
(Brave)” e “YouTube Music (Brave)”, e você escolhe qual quer; no Automático, vale a que estiver
tocando. Tocar, pausar, pular, avançar e o volume (o controle de volume do próprio site, que se mexe
junto) também vão direto pra aquela aba.

Sem a extensão, o resto funciona como antes; com música vindo do navegador, os botões de
aleatório e repetir do player ficam apagados e um clique explica o porquê, e o ♥ guarda a música
só nas Músicas curtidas.

**Instalar** (uma vez):

- **Chrome, Brave, Edge, Opera, Vivaldi**: abra `chrome://extensions` (ou `brave://extensions`…),
  ligue o **Modo do desenvolvedor**, clique em **Carregar sem compactação** e escolha a pasta da
  extensão.
- **Firefox** (121 ou mais novo): abra `about:debugging#/runtime/this-firefox`, clique em
  **Carregar extensão temporária…** e escolha o `manifest.json` da pasta da extensão. O Firefox só
  mantém extensões sem assinatura até fechar, então isso precisa ser repetido depois de reabrir
  (o Firefox Developer Edition e o Nightly mantêm com `xpinstall.signatures.required` em `false`).

A pasta: Configurações → Música → **Pasta da extensão** abre ela. No Linux é
`/usr/share/necos-miniplayer/extension` (ou `~/.local/share/…` se você instalou lá); no Windows, a
pasta `extension` ao lado do app. Navegadores instalados como Flatpak também funcionam.

**Parear** (uma vez por navegador): clique no ícone da extensão na barra do navegador e digite o
código de Configurações → Música → **Extensão do navegador** (ou aperte **Copiar** lá e cole:
ele pareia assim que é colado). Cada código pareia um navegador e
muda a cada 10 minutos; depois de pareado, o navegador continua pareado mesmo reiniciando o app
e o navegador.

**Privacidade**: a extensão só conversa com o app no seu computador (`127.0.0.1`, porta 47811),
nunca com um servidor. Só extensões de navegador conseguem se conectar (uma página da web não:
a origem é conferida), e só depois de parear; o app guarda só uma impressão digital da chave de
cada navegador. **Esquecer navegadores** em Configurações desfaz todos os pareamentos.

O que funciona onde (✅ testado no site de verdade · ⚠️ escrito mas não testado, ou em parte ·
❌ o site não tem isso). Tocar, pausar e pular funcionam em todos os sites abaixo; isto é o que a
extensão acrescenta:

| Onde | Aleatório | Repetir | ♥ na sua conta | Cores do site |
|---|---|---|---|---|
| **Spotify Web** | ⚠️ achado pelo id de teste; não testado com login | ⚠️ lido na página sem login; apertar não foi testado com login | ⚠️ não testado com login (descurtir passa pelo menu “Salvar em” do Spotify) | ✅ |
| **YouTube Music** | ⚠️ embaralha a fila uma vez: o YouTube Music não tem *modo* aleatório | ✅ desligado, tudo, uma | ⚠️ lido na página; apertar precisa de conta, não testado | ✅ |
| **YouTube** | ✅ em playlists (fora delas não existe) | ✅ playlist: desligado, tudo, uma; vídeo solto: repetir | ⚠️ lido na página; apertar precisa de conta, não testado | — |
| **SoundCloud** | ✅ | ✅ desligado, uma, tudo | ⚠️ o SoundCloud pede login pra tocar: não testado | — |
| **Deezer** | ⚠️ não testado (precisa de conta) | ⚠️ não testado | ⚠️ não testado | — |
| **Apple Music** (web) | ⚠️ não testado (precisa de conta) | ⚠️ não testado | ❌ (os favoritos ficam num menu) | — |
| **Tidal** (web) | ⚠️ não testado (precisa de conta) | ⚠️ não testado | ⚠️ não testado | — |

Os próprios apps não precisam da extensão:

| App | Aleatório | Repetir | ♥ |
|---|---|---|---|
| **Spotify** (desktop, Linux) | ✅ MPRIS | ✅ MPRIS | só nas Músicas curtidas daqui: o Spotify não deixa outros programas curtirem |
| **VLC, Rhythmbox, Strawberry, Elisa…** | quando o player oferece pelo MPRIS (o botão fica apagado quando não); não testado aqui | igual | nas Músicas curtidas daqui |
| Apps do **Windows** | quando o app oferece aos controles de mídia do Windows | igual | nas Músicas curtidas daqui |

Os sites mudam as páginas de vez em quando: se um botão parar de responder depois de uma
atualização do site, [abra um problema](https://github.com/CanetaDosBug/necos-miniplayer/issues)
dizendo qual site e qual botão. Os adaptadores são arquivos curtos em `extension/content/sites/`.

## Letras

Coloque um elemento **Letra** num player (ou escolha um dos modelos do filtro **Letras** da
galeria) e ligue
Configurações → Música → **Buscar letras na internet (lrclib.net)**. Isso vem **desligado**: só
com ele ligado, e só enquanto uma letra está na tela (no player ou no palco do editor), o
título, o artista, o álbum e a duração da música vão pro [LRCLIB](https://lrclib.net), uma
biblioteca de letras livre e aberta. As letras encontradas ficam guardadas no seu computador
(`~/.cache/necos-miniplayer/lyrics/` no Linux), então cada música só é buscada uma vez.

A letra rola como uma lista: cada linha sobe suave quando a próxima começa, cresce enquanto é
cantada e diminui depois, e a parte cantada **acende letra por letra** com uma borda suave,
chegando no fim da linha bem na hora em que o canto chega (palavra por palavra quando a letra tem
o tempo de cada palavra; senão, uma estimativa, então uma linha seguida de um solo de guitarra
não fica acendendo durante o solo inteiro). Pausas longas mostram três pontinhos se enchendo;
letras sem tempo marcado rolam devagar junto com a música. No editor você escolhe quantas linhas
aparecem antes e depois da que está sendo cantada (0 e 0 = só ela, trocando com as transições de
texto e continuando em mais linhas quando é comprida), como as palavras acendem (conforme são
cantadas, varredura suave, palavra por palavra, a linha inteira ou nada) e se elas mudam de cor
ou ganham um **risco de marca-texto** por trás, as cores das próximas linhas e das já cantadas, a duração e o movimento
da rolagem, o espaço entre as linhas, onde fica a linha cantada, bordas esmaecidas, esmaecer ou
desfocar as linhas mais distantes, brilho, tudo em maiúsculas e o espaçamento entre letras.
Linhas de exemplo mostram como fica.

A letra vem antes do canto (ou depois)? Configurações → Música → **Tempo da letra** ajusta pra
todas as músicas, e o menu do player → **Esta música → Letra** ajusta 0,25 s por vez só pra
aquela música (fica guardado), ou **busca a letra de novo**.

## Transmissões (OBS)

Configurações → Música → **Compartilhar o que está tocando com apps de transmissão** mantém dois
arquivos atualizados numa pasta (por padrão `~/.local/share/necos-miniplayer/now-playing/` no
Linux, `%LOCALAPPDATA%\necos-miniplayer\now-playing\` no Windows; o botão **Abrir pasta** mostra
onde):

- `now-playing.txt`: `Artista — Título`, numa linha só (vazio quando nada toca);
- `now-playing.json`: `title`, `artist`, `album`, `artUrl`, `player`, `position` e `length`
  (em segundos), `playing` e `updated` (o momento em que `position` valia).

No OBS: **Fontes → + → Texto (GDI+)** no Windows ou **Texto (FreeType 2)** no Linux, marque
**Ler do arquivo** e escolha o `now-playing.txt`. Os dois arquivos são gravados de uma vez, então
o OBS nunca lê meio título.

## Trocar de player sozinho

Configurações → Player flutuante → **Trocar de player sozinho**: escolha um player pra cada app
de música ("quando a música vem do Spotify → HUD Neon") e, se quiser, um pra noite (das 22:00 às
07:00 → Meia-noite). As regras agem quando outro app começa a tocar ou quando a noite começa ou
acaba; um player que você escolhe na mão fica até lá, e quando nenhuma regra vale mais, a sua
escolha volta.

## Músicas curtidas

Coloque um **botão ♥** no seu player (vários modelos já têm) e veja suas curtidas em **Músicas
curtidas** (Ctrl+3), de todos os apps juntos, com atalhos pra procurar cada uma no Spotify,
YouTube Music ou YouTube, e exportação em `.csv`. Os apps de música não deixam outros programas
curtirem na sua conta, então a lista fica aqui; com a [extensão do
navegador](#extensão-do-navegador), o ♥ também curte a música no site que está tocando (Spotify
Web, YouTube Music, YouTube, SoundCloud…) e mostra se ela já está curtida.

## Crie o seu player

Abra **Players**, escolha um modelo e clique em **Personalizar**, ou em **Novo player**.
Todo player é feito de camadas, com 13 tipos de elemento: formato (17 formatos prontos,
como retângulo com **cada canto arredondado do seu jeito**, squircle, nuvem e ingresso, uma
**forma que muda na batida**, uma bolha que **dança com a música**, qualquer SVG ou recorte por
imagem), capa do álbum (com furo de vinil de qualquer tamanho e cor), texto, **letra** (rolando,
com quantas linhas quiser antes e depois da cantada, acendendo as palavras letra por letra), barra de progresso,
botão (inclusive **curtir**), **controle de volume** (botão que vira controle deslizante,
cartão que aparece, controle sempre visível, **botão giratório** ou **barras crescentes**),
visualizador de som, orbe do grave,
imagem ou GIF, partículas, **lava** e **HTML e CSS** (cole componentes do
uiverse.io). Em **qualquer** elemento: animações, reação ao som, quando aparece (inclusive **só
com o mouse em cima**), o que o clique faz, brilho/sombra e como ele acompanha o player quando
é redimensionado. As cores podem acompanhar a música (`auto:main`, `auto:dark`…), ou você
mantém as suas e liga **Tingir com as cores do álbum** (clique num espaço vazio do palco → Na
tela): a paleta inteira puxa pra cor da capa, mantendo os tons claros e escuros, e o cinza
continua cinza.

Um player é um único arquivo `.neco` (JSON com as imagens, GIFs e fontes dentro). Exporte pela
galeria ou pelo editor e mande pra quem quiser; a pessoa importa com **Importar**, com um clique
duplo no arquivo, soltando ele na galeria ou na pasta dos players:

- Linux: `~/.local/share/necos-miniplayer/skins/`
- Windows: `%LOCALAPPDATA%\necos-miniplayer\skins\`

Por segurança, o elemento HTML/CSS roda **sem JavaScript** e sem acesso à internet ou a arquivos.

**Pacotes de modelos** (`.necopack`) levam vários players de uma vez: um ZIP comum com arquivos
`.neco` (em pastas ou não) e, se quiser, um `LICENSE` e um `README`. Eles são importados do mesmo
jeito. Cada player do pacote é conferido como um `.neco` avulso, e o pacote inteiro é recusado se
algum nome de arquivo apontar pra fora dele, se um player estiver quebrado, ou se tiver mais de
100 players ou passar de 160 MB descompactado. Pra criar um:
`zip -r meu-pacote.necopack *.neco LICENSE README.md`.

## Apoio e atualizações

O app pode mostrar um botão **Apoiar o Neco** (topo da janela, menu, Configurações → Sobre), procurar
uma vez por dia uma **versão nova** no GitHub e ter links pro site e pra página de problemas. Os
links do site e dos problemas apontam pra este repositório se não forem definidos de outro jeito
(vazio = sem link); o botão de apoio e a busca por atualizações só existem nas versões que definem:

```bash
cmake -S . -B build -DNECO_SUPPORT_URL=https://ko-fi.com/… \
      -DNECO_UPDATE_REPO=CanetaDosBug/necos-miniplayer \
      -DNECO_WEBSITE_URL=https://example.com -DNECO_ISSUES_URL=https://example.com/issues  # opcional
```

`-DNECO_DISABLE_UPDATE_CHECK=ON` deixa a busca por atualizações de fora (versões de loja e
Flatpak são atualizadas pela loja). Dá pra desligar a busca em Configurações → Geral; ela nunca
baixa nem instala nada sozinha.

## Compatibilidade

| | Sempre por cima | Entre monitores | Atalho global | Bandeja | Vidro fosco |
|---|---|---|---|---|---|
| **KDE Plasma** (Wayland/X11) | ✅ layer-shell | ✅ | ✅ Ctrl+Alt+M | ✅ | ✅ |
| **Hyprland, Sway** | ✅ layer-shell | ✅ | configure `necos-miniplayer --toggle` | ✅ (com uma barra com bandeja) | — |
| **GNOME** | ✅ (via XWayland) | ✅ | crie um atalho que rode `necos-miniplayer --toggle` | precisa da extensão AppIndicator | — |
| **Windows 10/11** | ✅ (some em jogos/vídeos em tela cheia) | ✅ | ✅ Ctrl+Alt+M | ✅ | — |

## Licença

[MIT](LICENSE). Feito com [Qt](https://www.qt.io) (LGPLv3). Fontes incluídas: Adwaita Sans e
Adwaita Mono (SIL OFL 1.1), Fantasque Sans Mono (SIL OFL 1.1), Noto Serif (Apache 2.0). Veja
[THIRD-PARTY.md](THIRD-PARTY.md).
