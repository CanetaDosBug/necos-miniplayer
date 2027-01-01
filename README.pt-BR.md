# Neco's Miniplayer

Um player de música pequeno que flutua na sua área de trabalho e fica com a cara que você quiser:
uma fita cassete, um disco na capa, um relógio de placas, a primeira página de um jornal. Pra Linux e
Windows. De graça e de código aberto.

[English](README.md)

![Seis dos players, se mexendo com a música](docs/demo.gif)

Ele não toca música. Ele mostra e controla o que já está tocando: Spotify, YouTube Music, SoundCloud,
VLC e quase tudo que tenha controles de mídia. Vídeos ficam de fora, pra um clipe não tomar o lugar da
sua música, até você [dizer o contrário](docs/guia.md#fontes-de-música).

## Baixar

**Windows 10 e 11**: baixe o instalador ou o zip portátil em
[Releases](https://github.com/CanetaDosBug/necos-miniplayer/releases).

**Linux** (x86-64): baixe o AppImage na mesma página, dê permissão de execução e abra. No Arch, no CachyOS
e parentes tem um pacote:

```bash
git clone https://github.com/CanetaDosBug/necos-miniplayer.git
cd necos-miniplayer/packaging/arch
makepkg -si
```

O pacote tem o que o AppImage não consegue levar: a sobreposição nativa no Wayland (o AppImage
passa pelo XWayland) e, no KDE, o atalho Ctrl+Alt+M e o vidro fosco. Com o `qt6-webengine` instalado,
ele também mostra o elemento de HTML e CSS. Pro AppImage, crie nas configurações do sistema um atalho
que rode ele com `--toggle`.

**Navegador**: com a [extensão](docs/guia.md#extensão-do-navegador), o aleatório, o repetir, o
curtir e o volume chegam no Spotify, no YouTube e no YouTube Music da aba que você escolher. O Spotify
e o YouTube Music também podem ganhar as cores do seu player.

## Escolha um player

São 25, e dá pra desmontar qualquer um no editor. As fotos, gravuras e pixel arts são de uso
livre, e o [THIRD-PARTY.md](THIRD-PARTY.md) diz quem fez o quê.

![Os 25 players que vêm com o app](docs/templates.jpg)

## Ou faça o seu

![O editor](docs/pt-BR/editor.png)

Os players são feitos de camadas: formas, texto, capa do álbum, botões, letra sincronizada,
visualizadores que escutam o som do computador, GIFs, HTML e CSS. Um player pronto é um arquivo
`.neco` que você manda pra um amigo.

## Bom saber

- Arraste pra qualquer lugar, até pra outro monitor. Dois cliques mostram os botões da janela, o
  botão direito abre o menu e a rodinha muda o volume do app de música.
- Ele não atrapalha jogos e vídeos em tela cheia, e some quando não tem nenhuma música pra mostrar.
- Escondeu? Clique no ícone da bandeja ou aperte Ctrl+Alt+M (Windows e KDE).
- Ele descansa quando a música pausa. E tem a opção **Reduzir movimento**.
- Sem conta e sem rastreamento. Ele usa a internet pra pegar a capa do álbum (quando o app de música
  só informa o endereço dela), pra ver uma vez por dia se saiu versão nova (dá pra desligar) e, só
  se você ligar, pras letras: título, artista, álbum e duração vão pro [LRCLIB](https://lrclib.net).

O [guia](docs/guia.md) explica o resto: fontes de música, letras, OBS, trocar de player por app ou
por horário, compartilhar, linha de comando.

## Compilar

Precisa de CMake 3.21, um compilador C++17 e Qt 6.8 ou mais novo (Base, Declarative, SVG,
Image Formats, ShaderTools, Tools, WebSockets, Wayland).

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
ctest --test-dir build --output-on-failure
cmake --install build --prefix ~/.local
```

Estes são opcionais, e cada um acrescenta uma coisa: `libpulse` (visuais que reagem ao som),
`layer-shell-qt` (sobreposição nativa no Wayland), `kglobalaccel` (atalho global no KDE),
`kwindowsystem` (vidro fosco no KDE), `qt6-webengine` (o elemento de HTML e CSS).

## Ajude

Players, traduções, avisos de erro e código são bem-vindos. Comece pelo
[CONTRIBUTING.md](CONTRIBUTING.md) (em inglês).

## Licença

[MIT](LICENSE). Feito com [Qt](https://www.qt.io) (LGPLv3). Fontes, fotos e ícones estão listados
em [THIRD-PARTY.md](THIRD-PARTY.md). Sem ligação com o Spotify, o YouTube ou qualquer outro serviço.
