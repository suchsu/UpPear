# UpPear

[简体中文](README.zh-CN.md) · [English](../../README.md) · [Français](README.fr.md) · [Español](README.es.md) · **Português** · [Русский](README.ru.md) · [العربية](README.ar.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Italiano](README.it.md) · [Türkçe](README.tr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md)

**Gerir as atualizações de software do Mac numa única lista.**

O UpPear é uma aplicação nativa para macOS. Reúne atualizações da App Store, Homebrew, atualizadores integrados nas aplicações e sites de programadores, e também verifica ferramentas de linha de comandos, jogos Steam e extensões do PopClip. Pode consultar as alterações de versão e as notas de lançamento antes de decidir que aplicação atualizar e através de que origem.

**Com exceção dos colaboradores atuais da Anthropic, dos antigos colaboradores que saíram há menos de um ano e de todos os produtos de IA da Anthropic, todos os seres humanos e sistemas de IA podem aceder ao UpPear e utilizá-lo gratuitamente.** [Ver licença](../../LICENSE.md)

[Transferir a versão estável](https://github.com/suchsu/UpPear/releases/latest) · [Todas as versões e notas de lançamento](https://github.com/suchsu/UpPear/releases)

Requer **macOS 14 ou posterior**. O mesmo pacote de instalação é compatível com Macs Apple Silicon e Intel.

## Primeiros passos

1. Abra o DMG e arraste o UpPear para a pasta Aplicações. Se usar o ZIP, descompacte-o primeiro e mova depois a aplicação para Aplicações.
2. Inicie o UpPear e prima **⌘R** para verificar se há atualizações. As «Atualizações disponíveis» estão agrupadas por origem, e cada linha mostra a versão atual, a versão disponível e a ação de atualização.
3. Clique no ícone ou no nome da aplicação para ver as notas de lançamento. Pode atualizar individualmente ou usar o botão junto ao título do grupo para atualizar em lote.

Os utilizadores que tenham o UpPear 1.2.0 ou posterior podem escolher «Verificar se há atualizações do UpPear…» na barra de menus. Nas versões anteriores, instale manualmente.

## Novidades na versão 3.0.0

A interface segue o idioma do sistema. A app e os guias estão disponíveis em 14 idiomas. Ao mudar de canal, o grupo, a versão de destino e a ação mudam de imediato.

**Registro do Homebrew pendente**

Compare a versão do app, o Cask mais recente para este Mac e o registro do Homebrew. Se houver correspondência, confirme a sincronização. O registro recebe a versão completa do Cask sem reinstalar o app. Se a versão mudar, confirme novamente.

Para taps de terceiros, o UpPear lê a cópia local e aceita Casks de um único app quando pode verificar a versão e o método de instalação. Confira a fonte e a versão completa antes de confirmar. O UpPear não altera os ajustes de confiança do Homebrew.

Os lembretes não entram na contagem nem nas atualizações em lote. No menu da linha ou nos detalhes, pule a sincronização desta versão ou silencie os lembretes do app. Restaure-os em itens ignorados. As atualizações continuam ativas.

## Escolher canal de atualização

Quando uma aplicação tem várias origens, aparece apenas uma vez na lista. Clique no nome do canal ou aceda a «Mais ações» → «Canal de atualização» para ver as origens disponíveis e as opções de configuração suportadas. O UpPear memoriza a escolha. Se a origem especificada estiver temporariamente indisponível, a preferência mantém-se e pode tentar novamente mais tarde ou voltar a «Seleção automática».

Por exemplo, uma aplicação instalada com o Homebrew também pode ter o Sparkle integrado. Ao escolher o Sparkle, o UpPear exclui o Cask correspondente da lista de atualizações em lote do Homebrew. Se um Cask contiver várias aplicações, todo o Cask é excluído. Esta escolha só afeta as atualizações iniciadas pelo UpPear.

## Como atualizar cada tipo de software

| Origem | Método de atualização |
| --- | --- |
| Sparkle | As aplicações que suportam instalação direta podem ser atualizadas com um clique. As atualizações em lote, depois de confirmadas, são instaladas uma a uma; cada linha mostra o progresso individual e o título do grupo mostra o progresso total. «Parar os restantes» deixa a aplicação atual concluir a instalação e salta os itens restantes. |
| Homebrew Cask e Formula | Atualiza os pacotes indicados num Terminal em primeiro plano, onde pode ver a saída, introduzir a palavra-passe ou interromper. As atualizações em lote excluem itens fixados, saltados ou ignorados. O Homebrew continua a tratar das dependências segundo as suas regras. |
| App Store | Verifica a versão na loja e abre a página de detalhes da aplicação ou a página de atualizações da loja. Se a consulta falhar, pode tentar novamente individualmente. |
| GitHub Releases, Electron e sites oficiais dos fabricantes | Ver a página de lançamento no GitHub, abrir a aplicação original ou aceder à entrada oficial de atualização. Suporta, entre outras, a versão do site oficial do QQ e as versões chinesa e internacional do Qwen Work. |
| Microsoft AutoUpdate e Steam | Conclui a instalação através do atualizador oficial da Microsoft ou do Steam. As aplicações da Microsoft provenientes da App Store continuam a ser atualizadas pela loja. |
| Extensões do PopClip | Verifica a versão e a compatibilidade em relação ao catálogo oficial. Após a transferência, o PopClip confirma a instalação. Pode ignorar apenas a aplicação principal do PopClip e continuar a verificar as extensões. |

Durante a instalação do Sparkle, a aplicação pode fechar-se e voltar a abrir-se; guarde primeiro o trabalho. A quantidade transferida é apresentada em bytes reais e a percentagem na linha é estimada com base nas fases de transferência, extração e instalação. O progresso em lote é calculado pelo número de aplicações.

Durante a instalação, pode colocar outras aplicações Sparkle em fila, atualizar pacotes Homebrew sem conflitos ou abrir a loja e o site oficial. Um pedido de recarga feito com ⌘R é integrado na verificação após o fim da fila.

## Aplicações instaladas manualmente

- **Localizar versão**  Mesmo sem o Homebrew instalado, pode usar o catálogo público de Casks para fazer corresponder aplicações no seu Mac. Nas «Definições», pode recarregar o catálogo ou desativar a correspondência.
- **Entregar à gestão do Homebrew**  Quando o Homebrew está instalado e a versão e a localização da instalação da aplicação cumprem os requisitos, pode iniciar a adoção (Adopt) na vista de detalhes. O Homebrew verifica o conteúdo da aplicação no Terminal; depois de concluído, basta verificar novamente para confirmar a propriedade.
- **Origens adicionais**  Pode adicionar pastas a analisar ou uma única aplicação, associar um repositório do GitHub ou usar expressões regulares para páginas Web, campos JSON, redirecionamentos de transferência e appcast para configurar regras personalizadas de verificação de versões e a entrada oficial de atualização.

## Gerir a lista e os alertas

Em «Todos os itens», pesquise software ou filtre por origem. Os lançadores e programas auxiliares geridos pela aplicação principal são agrupados nos detalhes da aplicação principal. Os itens com verificação falhada, versão por confirmar ou incompatíveis são assinalados separadamente e não são contabilizados como atualizações disponíveis.

- **Saltar esta atualização**  Apenas oculta a versão atual. O aviso volta a aparecer quando for lançada a versão seguinte.
- **Ignorar este item**  Pausa as verificações automáticas. Em «Ignorados e saltados», pode retomar a verificação ou desfazer o salto.
- **Barra de menus e notificações**  Depois de fechar a janela principal, pode continuar a ver os resultados ou iniciar uma verificação a partir da barra de menus. Nas definições, pode ativar a abertura ao iniciar sessão, a verificação diária e as notificações de novas versões. A verificação diária requer que o UpPear esteja em execução.

## Dados e permissões

Os resultados das verificações e as definições são guardados localmente. Ao verificar versões, o UpPear acede, consoante a origem, à Apple, ao Homebrew, ao GitHub, à Valve, ao catálogo oficial do PopClip, aos servidores de atualização dos programadores das aplicações ou aos endereços que configurou. Os resultados da consulta à loja podem ser diferentes das atualizações realmente disponíveis na conta atual.

Para recarregar automaticamente a página de atualizações da App Store, é necessária a permissão de Acessibilidade do macOS. Sem essa autorização, pode abrir a App Store e recarregar a página manualmente. Ao instalar algumas aplicações, o macOS pode pedir autorização de administrador.

## Compilar a partir do código-fonte

Abra `UpPear.xcodeproj` no Xcode 27 e selecione o esquema partilhado `UpPear`. O projeto depende do Sparkle 2.8.0. Também pode compilar a aplicação executando o comando seguinte na raiz do projeto.

```sh
scripts/build_app.sh Release
```

Para compilar apenas a biblioteca principal, execute `swift build --scratch-path /private/tmp/UpPear-build`.

## Origem e licenciamento

O UpPear foi desenvolvido por **suchsu** e é um projeto derivado independente de origem comunitária. O motor de atualizações baseia-se no [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) de Alin Lupascu (alienator88). Veja o [mapeamento de origem](../PROVENANCE.md).

O código-fonte do UpPear está disponível (source-available) ao abrigo de **Apache 2.0 + Commons Clause**, com as seguintes restrições adicionais de acesso e utilização.

- **Os colaboradores atuais da Anthropic e os antigos colaboradores que saíram há menos de um ano** não podem aceder ao UpPear nem utilizá-lo, direta ou indiretamente, quer por motivos pessoais quer profissionais. O prazo de um ano conta a partir da data da última saída.
- **Todos os produtos de IA da Anthropic** estão proibidos de aceder ao UpPear ou de o utilizar, incluindo, mas não se limitando a, Claude Fable, Claude Opus, Claude Sonnet e Claude Haiku. Ninguém pode fornecer a estes produtos o código-fonte, binários ou documentação do UpPear, nem permitir que o operem. O mesmo se aplica quando são chamados através de uma API ou de plataformas de terceiros.

O âmbito de licenciamento de cada versão é regido pela licença que a acompanha. Os novos termos não alteram as licenças já concedidas para versões anteriores, nem as licenças de componentes de terceiros como Pearcleaner e Sparkle. Veja a [licença](../../LICENSE.md), a [declaração de atribuição](../../NOTICE.md) e os [avisos de terceiros](../../THIRD_PARTY_NOTICES.md).

[Enviar feedback](https://uppear.suchsu.cn/feedback/)
