# Neco's Miniplayer: o guia

Tudo que o app faz, um assunto de cada vez. [Voltar pra página inicial](../README.pt-BR.md)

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

Pra controlar um vídeo do YouTube mesmo assim, instale a [extensão](#extensão-do-navegador) e
escolha a aba dele em **Fonte da música**, ou deixe o navegador em **Sempre**.

O navegador tem um único controle de mídia pra todas as abas: se um vídeo começar no mesmo
navegador da sua música pausada, o player continua mostrando a música em vez de sumir.

![Configurações de música](pt-BR/sources.png)

## Extensão do navegador

O navegador conta pro sistema o que está tocando, mas guarda pra si o aleatório, o repetir e o
botão de curtir, e mostra só uma aba, não importa quantas estejam tocando. A extensão roda na aba
do site de música e aperta os botões do próprio site quando você aperta os do player, com a conta
em que você já entrou lá. Cada aba vira uma fonte: "Spotify (Brave)", "YouTube Music (Brave)".
Escolha no menu do player (clique direito, **Fonte da música**) ou deixe no Automático. Ela também
pode vestir o Spotify e o YouTube Music com as cores, os cantos e a fonte do seu player.

Sem ela, a música do navegador aparece do mesmo jeito, com tocar, pausar e pular. O aleatório e o
repetir ficam apagados, e o coração guarda a música na lista do próprio app.

### Instalar

- **Chrome, Brave, Edge, Opera, Vivaldi**: abra `chrome://extensions`, ligue o **Modo do
  desenvolvedor**, clique em **Carregar sem compactação** e escolha a pasta da extensão.
- **Firefox** (121 ou mais novo): abra `about:debugging#/runtime/this-firefox`, clique em
  **Carregar extensão temporária** e escolha o `manifest.json` da pasta. O Firefox esquece a
  extensão quando fecha.

Configurações → Música → **Pasta da extensão** abre a pasta. Um navegador instalado como Flatpak
pode não enxergar ela: copie pra Área de Trabalho ou pra Downloads e carregue de lá.

### Parear

Clique no ícone da extensão. No app, Configurações → Música → **Extensão do navegador** mostra um
código: aperte **Copiar** e cole. É uma vez só por navegador e continua valendo depois de
reiniciar. **Esquecer navegadores** desfaz.

### O que funciona onde

| | Aleatório | Repetir | Curtir | Volume | Cores |
|---|---|---|---|---|---|
| Spotify | sim | sim | sim | sim | sim |
| YouTube Music | embaralha a fila uma vez | sim | sim | sim | sim |
| YouTube | em playlists | sim | sim | sim | |
| SoundCloud | sim | sim | não confirmado | | |
| Deezer, Tidal | não confirmado | não confirmado | não confirmado | | |
| Apple Music | não confirmado | não confirmado | não | | |

"Não confirmado" quer dizer que o código está lá, mas ninguém contou ainda se funciona com uma
conta conectada. Se você usa um desses, [conta pra gente](https://github.com/CanetaDosBug/necos-miniplayer/issues).
Os sites mudam as páginas: quando um botão parar de responder, diga qual site e qual botão. Cada
site é um arquivo curto em `extension/content/sites/`.

Os apps de computador não precisam da extensão. O Spotify pra Linux aceita aleatório e repetir
direto. Nenhum app de computador deixa outro curtir uma música, então ali o coração guarda na
lista do próprio app.

### Privacidade

A extensão conversa com o app no seu computador (`127.0.0.1`) e com mais nada. Páginas da web não
conseguem se conectar ao app, só extensões, e só depois de parear.
[Detalhes](privacy.md) (em inglês).

## Letras

Coloque um elemento **Letra** num player (ou escolha um player da prateleira **Letras** da
galeria) e ligue
Configurações → Música → **Buscar letras na internet (lrclib.net)**. Isso vem **desligado**: só
com ele ligado, e só enquanto um player com letra está na tela (ou no palco do editor), o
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
07:00 → Prédio à Noite). As regras agem quando outro app começa a tocar ou quando a noite começa ou
acaba; um player que você escolhe na mão fica até lá, e quando nenhuma regra vale mais, a sua
escolha volta.

## Músicas curtidas

Coloque um **botão de coração** no seu player (vários modelos já têm) e veja suas curtidas em **Músicas
curtidas** (Ctrl+3), de todos os apps juntos, com atalhos pra procurar cada uma no Spotify,
YouTube Music ou YouTube, e exportação em `.csv`. Os apps de música não deixam outros programas
curtirem na sua conta, então a lista fica aqui; com a [extensão do
navegador](#extensão-do-navegador), o coração também curte a música no site que está tocando (Spotify
Web, YouTube Music, YouTube, SoundCloud…) e mostra se ela já está curtida.

![Músicas curtidas](pt-BR/liked.png)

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
com o mouse em cima**, só quando a música tem letra ou só quando não tem), o que o clique faz,
brilho/sombra, um contorno da grossura que você quiser (letras que se leem sobre qualquer papel de
parede) e como ele acompanha o player quando é redimensionado.

Um título comprido rola, termina em “…”, quebra linhas ou **quebra linhas e diminui até caber**; nesse
modo, se ainda sobrar texto, ele rola inteiro com o mouse em cima do player. O texto também mostra o
relógio em pedaços (`{hour}`, `{minute}`, `{weekday}` e `{ampm}`, vazio num relógio de 24 horas), o
botão aceita uma imagem pra cada estado (parado, ligado, apertado) e a imagem repetida pode
**deslizar**, como nuvens ou uma estrada. As cores podem acompanhar a música (`auto:main`, `auto:dark`…), ou você
mantém as suas e liga **Tingir com as cores do álbum** (clique num espaço vazio do palco → Na
tela): a paleta inteira puxa pra cor da capa, mantendo os tons claros e escuros, e o cinza
continua cinza.

**Acompanha a música** faz um elemento andar, girar, crescer ou sumir aos poucos, em vez de dançar.
Ponha ele onde começa, diga até onde vai, e ele chega lá quando a música acaba (ou com o volume no
máximo). É assim que uma fita cassete enrola, que o ponteiro atravessa o mostrador de um rádio e que
um botão feito de imagem gira. *A partir* e *até* deixam isso só num trecho da música, como um
pôr do sol no último terço. Com **Tocando ou pausado**, ele vai quando a música começa e volta quando
ela para: é assim que um disco sai da capa. Ele também pode ser o ponteiro de um **VU**, dos dois lados ou de um só:
o 0 VU fica em 0,7 do caminho, e ele se mexe com a calma de um de verdade. Uma animação que só se
mexe com a música para onde está; um giro perde e ganha velocidade como um disco.

**Impressa como** transforma a capa ou uma imagem em pontinhos de jornal, gravura, duas tintas, tela
de 1 bit, pixels grandes ou teletexto, com a tinta e o papel que você escolher (o papel transparente
mostra o que está atrás).

![Adicionando um elemento](pt-BR/add-element.png)

Um player é um único arquivo `.neco` (JSON com as imagens, GIFs e fontes dentro). Exporte pela
galeria ou pelo editor e mande pra quem quiser; a pessoa importa com **Importar**, com um clique
duplo no arquivo, soltando ele na galeria ou na pasta dos players:

- Linux: `~/.local/share/necos-miniplayer/skins/`
- Windows: `%LOCALAPPDATA%\necos-miniplayer\skins\`

Por segurança, o elemento HTML/CSS roda **sem JavaScript** e sem acesso à internet ou a arquivos.

**Pacotes de modelos** (`.necopack`) levam vários players de uma vez: um ZIP comum com arquivos
`.neco` (em pastas ou não) e, se quiser, um `LICENSE` e um `README`. Importe com **Importar**, com
um clique duplo ou soltando na galeria (a pasta dos players só aceita arquivos `.neco`). Cada player do pacote é conferido como um `.neco` avulso, e o pacote inteiro é recusado se
algum nome de arquivo apontar pra fora dele, se um player estiver quebrado, ou se tiver mais de
100 players ou passar de 160 MB descompactado. Pra criar um:
`zip -r meu-pacote.necopack *.neco LICENSE README.md`.

## Compatibilidade

| | Sempre por cima | Entre monitores | Atalho global | Bandeja | Vidro fosco |
|---|---|---|---|---|---|
| **KDE Plasma** (Wayland/X11) | ✅ layer-shell | ✅ | ✅ Ctrl+Alt+M | ✅ | ✅ |
| **Hyprland, Sway** | ✅ layer-shell | ✅ | configure `necos-miniplayer --toggle` | ✅ (com uma barra com bandeja) | — |
| **GNOME** | ✅ (via XWayland) | ✅ | crie um atalho que rode `necos-miniplayer --toggle` | precisa da extensão AppIndicator | — |
| **Windows 10/11** | ✅ (some em jogos/vídeos em tela cheia) | ✅ | ✅ Ctrl+Alt+M | ✅ | — |

Isso vale pro app instalado. O AppImage passa pelo XWayland em qualquer Linux, sem Ctrl+Alt+M nem
vidro fosco: crie um atalho que rode o AppImage com `--toggle`.
