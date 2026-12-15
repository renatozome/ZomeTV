# ZomeTV

App de TV ao vivo para iPhone e iPad, feito em SwiftUI. Toca canais de playlists M3U (IPTV), mostra a programação de cada canal e também reproduz vídeos guardados no aparelho.

<p>
  <img src="docs/screenshots/abertura.png" width="200" alt="Tela de abertura do ZomeTV: fundo roxo com o Z no centro">
  <img src="docs/screenshots/canais.png" width="200" alt="Aba Canais: player, canal ao vivo com a programação e a lista de canais">
  <img src="docs/screenshots/biblioteca.png" width="200" alt="Aba Biblioteca: player e botões para importar vídeos de Arquivos ou Fotos">
</p>

<img src="docs/screenshots/deitado.png" width="620" alt="Com o iPhone deitado: player e programação à esquerda, lista de canais à direita">

## Funções

**Canais**
- Toca playlists M3U, de um link ou das sugestões prontas do projeto [iptv-org](https://github.com/iptv-org/iptv) (Brasil e Português)
- Várias playlists ao mesmo tempo, cada uma pode ser ligada ou desligada sem apagar
- Programação (EPG no formato XMLTV): o que passa agora, o que vem depois e o progresso do programa
- Busca, grupos de canais, Favoritos e Recentes
- Verifica quais canais estão fora do ar e pode escondê-los
- Quando um canal cai, avisa e oferece pular para o próximo

**Biblioteca**
- Importa vídeos do app Arquivos ou da galeria de Fotos
- Usa o mesmo player da aba Canais: trocar de aba não interrompe o vídeo

**Navegador**
- Navegador simples com atalhos para sites, versão para computador e abrir no Safari

**Reprodução**
- Picture in Picture e áudio em segundo plano
- Controles na tela bloqueada e na Central de Controle, com canal anterior e próximo
- Com o iPhone deitado, player e lista ficam lado a lado

**Aparência e acessibilidade**
- Tema escuro por padrão, com opção Claro ou Igual ao iPhone (em ⚙︎ Playlists → Aparência)
- Cores da marca tiradas do ícone, com contraste verificado para leitura
- Todos os botões e canais têm nomes para o VoiceOver

## Requisitos

- Xcode 27 ou mais novo
- iOS ou iPadOS 27.2 ou mais novo

## Como rodar

1. Abra `CarTV.xcodeproj` no Xcode.
2. Escolha o esquema **CarTV** e um simulador ou o seu iPhone.
3. Rode com **⌘R**.

Sem nenhuma playlist configurada, o app usa uma playlist de exemplo com streams de teste da Apple. Para usar canais de verdade, toque em ⚙︎ e adicione um link M3U ou uma das sugestões.

Para instalar num iPhone, escolha a sua equipe de desenvolvimento em **Signing & Capabilities**.

## Estrutura do código

| Arquivo | O que faz |
| --- | --- |
| `CarTV/CarTVApp.swift` | Entrada do app e as três abas |
| `CarTV/ContentView.swift` | Aba Canais: lista, filtros, cartão do canal ao vivo |
| `CarTV/LibraryView.swift` | Aba Biblioteca |
| `BrowserView.swift`, `CarTV/BrowserHomeView.swift` | Aba Navegador e tela de atalhos |
| `SettingsView.swift` | Playlists e aparência |
| `CarTV/PlaybackCenter.swift` | Player único compartilhado pelas abas Canais e Biblioteca |
| `CarTV/NowPlayingManager.swift` | Informações e controles na tela bloqueada |
| `PlaylistStore.swift`, `CarTV/M3UParser.swift` | Baixa e interpreta as playlists M3U |
| `CarTV/EPG.swift` | Baixa e interpreta a programação XMLTV |
| `ChannelChecker.swift` | Verifica quais canais estão no ar |
| `CarTV/LibraryStore.swift` | Favoritos e histórico |
| `CarTV/LocalLibrary.swift`, `CarTV/LocalVideosList.swift` | Vídeos importados |
| `CarTV/Brand.swift` | Cores da marca, selo AO VIVO e opção de tema |
| `CarTV/LaunchScreen.storyboard` | Tela de abertura |

Os modelos usam `@Observable`, e a tela de canais é dividida em views pequenas para que cada mudança redesenhe só a parte afetada.

## Licença

Distribuído sob a licença MIT. Veja o arquivo [LICENSE](LICENSE).

## Aviso

O ZomeTV não inclui nem distribui canais. Ele só toca as playlists que você adiciona. As sugestões são listas públicas do projeto iptv-org, que não garantem que todos os canais funcionem.
