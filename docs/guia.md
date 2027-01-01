# Neco's Miniplayer: o guia

[Voltar pra página inicial](../README.pt-BR.md)

## Como usar

| No player flutuante | |
|---|---|
| Arrastar pelo fundo | Move pra qualquer monitor. Encaixa nas bordas da tela. |
| Dois cliques no fundo | Por padrão, mostra ou esconde **Encolher numa bolha**, **Esconder o player**, **Menu** e a alça pra mudar o tamanho, se o player permitir |
| Botão direito | **Trocar de player**, **Monitor**, **Fonte da música**, **Músicas curtidas…**, **Travar posição**, **Clique atravessa (ignorar o mouse)**… |
| Clique do meio | Tocar / pausar |
| Rodinha do mouse | Muda o volume do app de música em 5%. Se não encontrar a saída de áudio do app, muda o do sistema |
| Ctrl + rodinha no fundo | Muda o tamanho do player. Se o tamanho for fixo, muda o zoom geral |
| Rodinha numa barra de progresso interativa | Avança ou volta 5 segundos se a faixa permitir. Numa barra de volume, muda o volume em 5% |

O menu também tem **Esta música** (copiar o nome, ou procurar no Spotify, YouTube Music ou
YouTube) e um **Timer pra dormir** que pausa a música em 15, 30, 60 ou 90 minutos (um player pode
ter um botão de lua pra isso também).

Em **Configurações → Player flutuante → Botões da janela**, a opção padrão é **Como o player pedir**.
Dá pra escolher entre dois cliques, passar o mouse por cima ou nunca mostrar os botões.
O player Janela também tem botões próprios pra encolher e esconder. Por padrão, o player
continua na tela quando você pausa. Dá pra fazer ele sumir depois de quatro segundos.

Pra trazer de volta, clique no ícone da bandeja ou rode `necos-miniplayer --toggle`.
No Windows e no KDE com KGlobalAccel, **Ctrl+Alt+M** faz a mesma coisa. Pra mudar o atalho,
vá em **Configurações → Player flutuante → Mostrar ou esconder de qualquer lugar**.
Um clique na bolha abre o player de novo.

Digite `necos-miniplayer` seguido das opções ou arquivos abaixo. Se precisar, use o caminho completo do app.

| Linha de comando | |
|---|---|
| `necos-miniplayer` | Abre o app com a galeria (se ele já estiver aberto, só a galeria) |
| `--tray` | Abre sem mostrar nenhuma janela, do jeito que ele abre junto com o computador |
| `--toggle` | Mostra ou esconde o player |
| `--use turntable` ou `--use "Disco na capa"` | Troca pelo ID ou pelo nome e mostra o player. O nome em português funciona com o app em português |
| `--screen DP-1` | Manda pra outro monitor. Use um nome da lista do `--diagnose` |
| `--editor`, `--gallery` | Abre o editor ou a galeria |
| `--diagnose` | Mostra os monitores, os apps de música e os dados da captura de áudio e sai |
| `--render skins/sleeve.neco --out player.png` | Salva um PNG a partir da pasta do projeto. Repita `--render` e passe uma pasta em `--out` pra salvar um PNG por player |
| Com `--render` | Experimente `--art qml/engine/samples/odeon.webp` ou `--no-art`, `--paused`, `--hover`, `--at 0.5` (na metade) ou `--volume 0.3` (30%). A posição e o volume vão de 0 a 1 |
| `--help` | Todas as opções, inclusive tamanho, escala e quadros da animação |
| `file.neco`, `pack.necopack` | Importa um player ou todos os players de um pacote de modelos |

Pra mudar os dados da música de exemplo, rode este comando na pasta do projeto.

```bash
necos-miniplayer --render skins/sleeve.neco --out player.png --song "Título|Artista|Álbum"
```

## Fontes de música

**Configurações → Música → Filtrar por app** vem ligado. O player guarda a lista dos apps
que encontra. As abas da extensão seguem a regra do navegador.

- **Sempre** é o padrão pra apps de música conhecidos, como Spotify, VLC, Rhythmbox e Elisa.
- **Só música** é o padrão pra navegadores e apps desconhecidos. Primeiro o player confere o site.
  Aceita YouTube Music, Spotify Web e SoundCloud e ignora sites como YouTube e TikTok.
  Se não reconhecer o site, procura um álbum ou um nome de artista que termine em ` - Topic`.
- **Nunca**: o app é ignorado.

Pra controlar um vídeo do YouTube, deixe o navegador em **Sempre** ou instale a
[extensão](#extensão-do-navegador) e escolha a aba em **Fonte da música**. **Nunca** bloqueia
até a aba que você escolher.

Se o navegador passar a mostrar um vídeo no lugar da música e o filtro ignorar o vídeo,
a música continua na tela como pausada. Às vezes é preciso pausar ou fechar o vídeo pra voltar a ouvir a música.

![Configurações de música](pt-BR/sources.png)

## Extensão do navegador

O navegador costuma passar pro sistema um controle de mídia só pra todas as abas. A extensão
usa os botões do próprio site e a conta que você já usa nele. Cada aba compatível com uma faixa
vira uma fonte, como “Spotify (Brave)” ou “YouTube Music (Brave)”. Clique com o botão direito no
player e escolha a aba em **Fonte da música** ou deixe em **Automático (o que estiver tocando)**.
O Spotify e o YouTube Music podem usar as cores do player e a fonte, quando disponível.
O Spotify também copia o arredondado dos cantos. As fontes que você importar ficam só no player.

Sem a extensão, os controles de sempre do navegador continuam funcionando. Os botões de
aleatório e repetir ficam apagados quando não estão disponíveis. O coração salva a música no computador.

### Instalar

- **Chrome, Brave, Edge, Opera, Vivaldi**: abra `chrome://extensions`, ligue o **Modo do
  desenvolvedor**, clique em **Carregar sem compactação** e escolha a pasta da extensão.
- **Firefox** (121 ou mais novo): abra `about:debugging#/runtime/this-firefox`, clique em
  **Carregar extensão temporária** e escolha o `manifest.json` da pasta. O Firefox esquece a
  extensão quando fecha.

No app instalado e no AppImage, abra **Configurações → Música → Pasta da extensão**.
Se o navegador instalado por Flatpak não enxergar a pasta, copie pra Área de Trabalho
ou pra Downloads e carregue de lá.

### Parear

Em **Configurações → Música → Extensão do navegador**, deixe **Conectar à extensão do navegador**
ligado e clique em **Copiar**. Abra a extensão
e cole o código de seis dígitos. Cada código vale uma vez e muda a cada dez minutos.
Recarregue as abas de música que já estavam abertas. O pareamento continua valendo depois de
reiniciar, até você usar **Esquecer navegadores** ou remover a extensão. No Firefox, se a instalação for temporária, talvez precise parear de novo.

### Controles por site

| | Aleatório | Repetir | Curtir | Volume | Cores |
|---|---|---|---|---|---|
| Spotify | sim | sim | sim | sim | sim |
| YouTube Music | embaralha a fila uma vez | sim | sim | sim | sim |
| YouTube | em playlists | repete o vídeo ou a playlist | sim | sim | não |
| SoundCloud | sim | sim | não confirmado | se disponível | não |
| Deezer, Tidal | não confirmado | não confirmado | não confirmado | se disponível | não |
| Apple Music | não confirmado | não confirmado | não | se disponível | não |

“Se disponível” quer dizer que a extensão tenta ajustar o volume direto no áudio ou vídeo da página.
“Não confirmado” quer dizer que o código pro botão existe, mas falta conferir com uma conta conectada.
Se você usa um desses sites, [conta pra gente](https://github.com/CanetaDosBug/necos-miniplayer/issues).
Os sites mudam as páginas: quando um botão parar de responder, diga qual site e qual botão. Cada
site é um arquivo curto em `extension/content/sites/`.

Os apps de computador não precisam da extensão. O aleatório e o repetir funcionam quando o app
oferece esses botões nos controles de mídia do sistema. O coração guarda a música na lista do Neco.

### Privacidade

A extensão se conecta ao app neste computador (`127.0.0.1`). Depois de parear, ela envia pro app
o endereço completo e os dados de reprodução das abas de música compatíveis. As curtidas podem ir pra sua conta no site.
[Detalhes](privacy.md) (em inglês).

## Letras

Coloque um elemento **Letra** num player (ou escolha um player da prateleira **Letras** da
galeria) e ligue
Configurações → Música → **Buscar letras na internet (lrclib.net)**. A busca vem **desligada**.
Se você ligar, o app busca a letra quando o player na tela ou no editor usa uma camada de
letra. Também busca se alguma camada só aparece quando tem letra ou quando falta. O [LRCLIB](https://lrclib.net) recebe
o título e o artista. Se o app souber a duração, manda também o álbum e a duração. No Linux,
as letras costumam ficar em `~/.cache/necos-miniplayer/lyrics/`. Ao abrir, o app apaga o que
ficou 180 dias sem uso. Se não achar a letra, espera sete dias pra tentar de novo sozinho.

Por padrão, a linha cresce na hora de cantar e depois encolhe e sobe. As palavras vão acendendo
no ritmo do canto. Se a letra não trouxer o tempo de cada palavra, o player estima o ritmo.
Nas pausas longas, três pontinhos vão se enchendo. Letras sem tempo marcado rolam devagar com a música.

No editor, dá pra mostrar até quatro linhas antes da atual e seis depois. O padrão é uma antes e uma depois. Deixe os dois valores em zero pra ver só a linha atual, com uma transição de texto.
Se a frase for comprida, dá pra quebrar a linha, diminuir a fonte ou cortar com “…”.
Use a música de exemplo pra ver como fica.

As palavras podem acender aos poucos, uma por vez ou a linha inteira de uma vez. Dá pra
desligar o destaque, trocar a cor do texto ou passar um **marca-texto** por trás dele.
Você também escolhe a cor das linhas que já passaram e das que vêm depois, o jeito e a velocidade
da rolagem, os espaços entre linhas e letras e a posição da linha atual. Dá pra suavizar as
bordas, desfocar as outras linhas, pôr brilho e deixar tudo em maiúsculas.

**Configurações → Música → Tempo da letra** adianta ou atrasa todas as letras em até dois segundos.
Pra ajustar só a música atual, clique com o botão direito no player e abra **Esta música → Letra**.
Cada clique muda 0,25 s, até dez segundos pra cada lado. O app guarda o ajuste. **Buscar a letra
de novo** apaga o resultado salvo dessa música e consulta o LRCLIB outra vez.

## Transmissões (OBS)

Ligue **Configurações → Música → Compartilhar o que está tocando com apps de transmissão**.
Clique em **Abrir pasta** pra ver os arquivos. O padrão é `~/.local/share/necos-miniplayer/now-playing/`
no Linux ou `%LOCALAPPDATA%\necos-miniplayer\now-playing` no Windows.

- `now-playing.txt` traz `Artista — Título` numa linha em UTF-8, ou só o título se faltar o artista.
  O texto continua lá quando você pausa e fica vazio quando não tem título.
- `now-playing.json` traz `title`, `artist`, `album`, `artUrl`, `player`, `text`, `playing`,
  `position` e `length` em segundos e `updated` (UTC, ISO 8601). A posição vale pro instante
  de `updated`. O arquivo muda quando você troca de faixa ou de fonte, pausa ou volta a tocar.

No OBS, em **Fontes → +**, adicione **Texto (GDI+)** no Windows ou **Texto (FreeType 2)** no Linux.
Marque **Ler do arquivo** e escolha `now-playing.txt`. O app substitui cada arquivo de uma vez.

## Trocar de player sozinho

Configurações → Player flutuante → **Trocar de player sozinho**: escolha um player pra cada app
de música ("quando a música vem do Spotify → Disco na capa") e, se quiser, um pra noite (das 22:00 às
07:00 → Anoitecer). A regra do app tem prioridade sobre a da noite. Se você escolher um player
na mão, ele fica até mudar o app ou até a noite começar ou acabar. Quando nenhuma regra vale mais,
sua escolha volta. Parar a música não troca o player.

## Músicas curtidas

Cartão, Controles, Teletexto e Rádio FM já têm coração. Pra colocar um, escolha **Botão** e, em **Ação**,
selecione **Curtir (salvar nas suas curtidas)**. Em **Músicas curtidas** (Ctrl+3 no app),
dá pra ver as músicas de todos os apps, procurar cada uma no Spotify, YouTube Music ou YouTube
e exportar a lista em `.csv`. Com a [extensão](#extensão-do-navegador), o coração mostra e muda
a curtida no site quando ele permite. Tirar uma música da lista só apaga a curtida no computador.

![Músicas curtidas](pt-BR/liked.png)

## Crie o seu player

Abra **Players**, escolha um modelo e clique em **Personalizar**, ou em **Novo player**.
**Salvar** (Ctrl+S) cria uma cópia se o player veio com o app. Daí em diante você salva
por cima da sua cópia. **Ver na tela** (Ctrl+P) mostra as mudanças no player flutuante.
**Usar este player** (Ctrl+Enter) salva e já troca o player. Aperte A pra adicionar uma
camada. São 13 tipos de elemento.

**Testar troca de música** mostra a transição sem pular a música que você está ouvindo.
Use **Com o mouse em cima** pra ver as camadas que aparecem ou somem ao passar o mouse.
Nos players de tamanho livre, arraste **Testar tamanhos** pra ver como fica sem mexer no
tamanho original. Dê dois cliques ali pra voltar.

![Adicionando um elemento](pt-BR/add-element.png)

| Elemento | O que faz |
|---|---|
| **Formato** | 17 opções prontas, como retângulo com cantos independentes, squircle, nuvem, ingresso, uma forma que muda na batida e uma bolha que dança com a música. Também dá pra usar um caminho SVG ou recortar com uma imagem. Preencha com cor, degradê (até cônico giratório), imagem ou capa desfocada. A borda pode brilhar, girar ou ter tracinhos que andam. **Vidro e profundidade** dá brilho, relevo e luz por dentro. No KDE dá pra desfocar a janela atrás do player. |
| **Capa do álbum** | Retângulo com cantos arredondados ou círculo. Dá pra pôr brilho, girar como um disco e escolher a cor e o diâmetro do furo (4 a 60% do lado menor). Troque a capa na hora ou escolha uma das oito transições. Dá pra escolher uma imagem pra quando faltar capa. |
| **Texto** | Use uma fonte do sistema, uma das 15 famílias do app ou um arquivo TTF ou OTF seu. Ajuste alinhamento, altura da linha, contorno e transições. Se o texto não couber, dá pra rolar, cortar com “…”, quebrar linhas, diminuir a fonte ou quebrar linhas e diminuir a fonte ao mesmo tempo. Os campos de música e relógio estão logo abaixo. |
| **Letra** | Linhas sincronizadas, destaque das palavras e pausas. Veja os limites e ajustes de tempo em [Letras](#letras). |
| **Barra de progresso** | Tempo da música ou volume do app ou do sistema em barra, linha, neon, onda, anel, pontos ou blocos. Nas barras retas, escolha pontas retas ou arredondadas e posição no alto, no meio ou embaixo. Dá pra ajustar o tamanho do botão de arrastar (0,4 a 3), menos nos pontos e blocos. |
| **Botão** | Tocar, pausar, trocar de faixa, avançar ou voltar 10 s, ligar o aleatório, repetir, mudar o volume do sistema, silenciar, curtir, ligar o timer, abrir o app de música, encolher, esconder ou abrir um menu. Use um ícone ou imagens suas pro botão normal, ligado e apertado. Dá pra escolher círculo, quadrado arredondado, contorno ou esfera de vidro e animar o clique. |
| **Controle de volume** | Botão que vira controle deslizante, controle que aparece num cartão ou fica sempre à vista, botão giratório (desenhado ou com imagem sua) ou barras crescentes. Escolha o volume do sistema ou do app. Se não achar a saída de áudio do app, o controle muda o volume do sistema. |
| **Visualizador de som** | Barras simples ou espelhadas, ondas, raios, anéis que pulsam, pontos de LED ou osciloscópio. Dá pra ligar o efeito arco-íris. |
| **Orbe do grave** | Bola que pulsa com o grave e pode soltar ondas na batida. |
| **Imagem ou GIF** | PNG, GIF animado, WebP, SVG, pixel art sem suavização, moldura em nove partes ou imagem repetida que desliza como nuvens ou uma estrada. Dá pra remover uma cor de fundo, mudar as cores na batida e fazer o GIF rodar só com música ou acelerar com o som. Também pode ser uma forma simples, como um coração ou uma estrela. |
| **Partículas** | Brilhos, neve, bolhas, corações, notas, estrelas, patinhas ou uma imagem sua. Podem sair de uma vez na batida. |
| **Lava** | Bolhas que passeiam, crescem com a música e se juntam como numa luminária de lava. |
| **HTML e CSS** | Cole HTML e CSS com degradês, animações com keyframes, filtros e pseudoelementos. Precisa do Qt WebEngine. |

**Texto** aceita `{title}` `{artist}` `{album}` `{position}` `{duration}` `{remaining}` `{player}`
`{status}` `{volume}` (do sistema) e `{sleep}` (minutos que faltam, vazio com o timer desligado).
Pro relógio, use `{time}` `{date}` `{hour}` `{minute}` `{weekday}` `{day}` (o dia da semana, curto) e
`{ampm}` (vazio no formato de 24 horas). Palavra que depende de um deles se escreve assim:
`{artist?de }{artist}` deixa o “de” de fora quando a música não tem artista.

**Quebrar linhas e diminuir até caber** respeita o **Menor tamanho**. Se ainda terminar em “…”, passe
o mouse sobre o player pra ler tudo rolando numa linha só. Quando você tira o mouse, o texto volta
ao normal. A rolagem só funciona com as animações rodando e **Reduzir movimento** desligado.

Qualquer camada pode flutuar, pular, girar ou pulsar. Dá pra fazer a camada crescer, pular, girar,
piscar ou brilhar com os graves, médios, agudos, volume geral, batidas ou medidor VU. Você pode
pôr brilho, sombra ou contorno de até 8 px, escolher o que o clique faz e quando a camada aparece.
Experimente mostrar o título por seis segundos na troca de música e de novo quando o mouse passar
por cima. Também dá pra mostrar só ao tocar ou pausar, com o mouse em cima ou fora, com ou sem
letra, com ou sem capa. Nos players de tamanho livre, escolha como a camada se move, estica, muda
de tamanho ou some quando falta espaço.

**Acompanha a música** faz a camada andar, girar, mudar de tamanho ou aparecer e sumir aos poucos
conforme a música avança ou o volume do app muda. No Rádio FM, o mostrador gira e o ponteiro
fica parado. **A partir deste ponto (0 a 1)** e **Até este ponto (0 a 1)** limitam o movimento a
um trecho. Com **Tocando ou em pausa**, o disco sai da capa quando a música toca e volta quando
você pausa. O ponteiro do VU pode acompanhar um canal ou os dois. O zero fica a uns 71% do caminho.
Uma animação que só se mexe com a música para onde está. Um giro perde e ganha velocidade como um disco.

**Impressa como** mostra a capa ou uma imagem em preto e branco, pixels grandes, blocos de
teletexto, pontinhos de jornal, traços de gravura, duas tintas ou tela de 1 bit. Nas quatro
últimas opções, você escolhe as cores da tinta e do papel. Papel transparente mostra o que está atrás.

Clique no quadradinho de uma cor pra escolher outra: o player vai mudando junto, as cores que ele
já tem ficam à mão, e o conta-gotas pega uma de qualquer lugar da tela. As cores `auto:main`,
`auto:second`, `auto:dark`, `auto:light` e `auto:text` vêm da capa e mudam aos poucos. Se
preferir, mantenha as suas e ligue **Tingir com as cores do álbum** (aperte Esc pra tirar a
seleção e abra **Na tela**). Os tons puxam pra cor da capa sem mudar a claridade nem os cinzas.

### Compartilhar players

O `.neco` é um arquivo JSON com as imagens, GIFs e fontes importadas que as camadas usam.
O limite é de 40 MiB por player, 300 camadas e 12 MiB por imagem ou fonte que você adicionar.
Exporte pela galeria ou pelo editor (Ctrl+E no editor). Pra abrir, use **Importar**, dê dois
cliques se o arquivo estiver associado ao app, solte na galeria ou copie pra pasta dos players:

- Linux: `~/.local/share/necos-miniplayer/skins/`
- Windows: `%LOCALAPPDATA%\necos-miniplayer\skins`

Por segurança, o elemento HTML/CSS roda **sem JavaScript** e sem acesso à internet ou a arquivos.

**Pacotes de modelos** (`.necopack`) são arquivos ZIP sem senha com os arquivos `.neco` soltos ou
em pastas. Use Deflate ou deixe sem compressão. Importe com **Importar**, com dois cliques se
o arquivo estiver associado ao app ou soltando na galeria (a pasta dos players só aceita arquivos
`.neco`). Um caminho inseguro ou um player inválido impede a importação do pacote inteiro.
O limite é de 100 players e 200 itens contando as pastas. O ZIP pode ter até 120 MiB.
Descompactado, são até 40 MiB por arquivo e 160 MiB no total.

No terminal do Linux, entre na pasta dos players e rode
`python3 -m zipfile -c meu-pacote.necopack *.neco LICENSE README.md`.
Se não tiver `LICENSE` ou `README.md`, tire o que faltar do comando.

## Compatibilidade

| | Sempre por cima | Entre monitores | Atalho global | Bandeja | Vidro fosco |
|---|---|---|---|---|---|
| **KDE Plasma** | ✅ layer-shell no Wayland, opção da janela no X11 | ✅ | ✅ Ctrl+Alt+M | ✅ | ✅ com desfoque do KWin |
| **Hyprland, Sway** | ✅ layer-shell | ✅ | configure `necos-miniplayer --toggle` | ✅ (com uma barra com bandeja) | — |
| **GNOME** | ✅ XWayland em sessões Wayland | ✅ | crie um atalho que rode `necos-miniplayer --toggle` | precisa de suporte à bandeja, como AppIndicator | — |
| **Windows 10/11** | ✅ por padrão some quando o Windows detecta um app em tela cheia | ✅ | ✅ Ctrl+Alt+M | ✅ | — |

No Linux, a tabela considera uma compilação com as bibliotecas opcionais do ambiente gráfico.
Em sessões Wayland, o GNOME e o AppImage normalmente usam XWayland. No X11 e no XWayland,
o gerenciador de janelas decide o que fica por cima de apps em tela cheia. O AppImage vem sem
o atalho global, o vidro fosco do KDE e o Qt WebEngine. Crie um atalho que abra o AppImage com `--toggle`.
