# UpPear

[简体中文](README.zh-CN.md) · [English](../../README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [العربية](README.ar.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · **Italiano** · [Türkçe](README.tr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md)

**Gestisci gli aggiornamenti software del tuo Mac in un unico elenco.**

UpPear è un'app nativa per macOS. Riunisce in un unico posto gli aggiornamenti provenienti da App Store, Homebrew, dagli updater integrati nelle app e dai siti degli sviluppatori, e controlla anche gli strumenti da riga di comando, i giochi Steam e le estensioni di PopClip. Puoi prima consultare i cambi di versione e le note di rilascio, poi decidere quale app aggiornare e da quale canale.

**Fatta eccezione per i dipendenti Anthropic, gli ex dipendenti che hanno lasciato l'azienda da meno di un anno e tutti i prodotti AI di Anthropic, chiunque, persone e sistemi AI, può accedere a UpPear e usarlo gratuitamente.** [Vedi la licenza](../../LICENSE.md)

[Scarica la versione stabile](https://github.com/suchsu/UpPear/releases/latest) · [Tutte le versioni e il changelog](https://github.com/suchsu/UpPear/releases)

Richiede **macOS 14 o versioni successive**. Lo stesso pacchetto è compatibile con Apple Silicon e con i Mac Intel.

## Per iniziare

1. Apri il DMG e trascina UpPear nella cartella Applicazioni. Se usi lo ZIP, scompattalo e sposta l'app in «Applicazioni».
2. Avvia UpPear e premi **⌘R** per controllare gli aggiornamenti. «Aggiornamenti disponibili» è raggruppato per origine; ogni riga mostra la versione attuale, la versione disponibile e l'azione di aggiornamento.
3. Fai clic sull'icona o sul nome dell'app per vedere le note di rilascio. Puoi aggiornare una singola app oppure in blocco con il pulsante accanto al titolo del gruppo.

Chi ha installato UpPear 1.2.0 o una versione successiva può scegliere «Controlla aggiornamenti di UpPear…» dalla barra dei menu. Con versioni precedenti l'installazione va fatta manualmente.

## Novità della 3.0.0

L’interfaccia segue la lingua di sistema. App e guide sono disponibili in 14 lingue. Cambiando canale si aggiornano subito gruppo, versione di destinazione e azione.

**Registro Homebrew da sincronizzare**

Confronta la versione dell’app, il Cask più recente per questo Mac e il registro Homebrew. Se le versioni corrispondono, conferma la sincronizzazione. Verrà registrata la versione completa del Cask senza reinstallare l’app. Se la versione cambia, occorre una nuova conferma.

Per i tap di terze parti, UpPear legge la copia locale e supporta i Cask con una sola app se può verificarne la versione e il metodo di installazione. Controlla la fonte e la versione completa prima di confermare. UpPear non modifica le impostazioni di attendibilità di Homebrew.

I promemoria sono esclusi dal conteggio e dagli aggiornamenti in gruppo. Dal menu della riga o nei dettagli puoi saltare la sincronizzazione di questa versione o ignorare i promemoria dell’app. Puoi ripristinarli negli elementi ignorati. Gli aggiornamenti restano attivi.

## Scegli il canale di aggiornamento

Quando un'app ha più origini, nell'elenco compare una sola volta. Fai clic sul nome del canale o apri «Canale di aggiornamento» da «Altre azioni» per vedere le origini disponibili e le opzioni di configurazione supportate. UpPear ricorda la scelta. Se l'origine indicata non è temporaneamente disponibile, la preferenza resta salvata: puoi riprovare più tardi o tornare a «Selezione automatica».

Per esempio, un'app installata con Homebrew può includere anche Sparkle. Se scegli Sparkle, UpPear esclude il Cask corrispondente dall'aggiornamento in blocco di Homebrew. Se un Cask contiene più app, viene escluso l'intero Cask. Questa scelta vale solo per gli aggiornamenti avviati da UpPear.

## Come si aggiornano i vari tipi di software

| Origine | Modalità di aggiornamento |
| --- | --- |
| Sparkle | Le app che supportano l'installazione diretta si aggiornano con un clic. L'aggiornamento in blocco, dopo la conferma, installa un'app alla volta: ogni riga mostra l'avanzamento della singola voce e il titolo del gruppo quello complessivo. «Interrompi i successivi» lascia completare l'installazione dell'app in corso e poi salta le voci rimanenti. |
| Homebrew Cask e Formula | Aggiorna i pacchetti indicati in un Terminale in primo piano, dove puoi vedere l'output, inserire la password o interrompere l'operazione. L'aggiornamento in blocco esclude le voci fissate, saltate o ignorate. Homebrew gestisce comunque le dipendenze secondo le proprie regole. |
| App Store | Verifica la versione nello store e apre la scheda dell'app o la pagina di aggiornamento dello store. Se la verifica fallisce, puoi riprovare la singola voce. |
| GitHub Releases, Electron e sito del produttore | Apre la pagina delle release su GitHub, l'app originale o il portale ufficiale di aggiornamento. Supporta, tra gli altri, la versione ufficiale di QQ e Qwen Office nelle edizioni cinese e internazionale. |
| Microsoft AutoUpdate e Steam | L'installazione avviene tramite l'updater ufficiale di Microsoft o Steam. Le app Microsoft provenienti dall'App Store continuano ad aggiornarsi dallo store. |
| Estensioni di PopClip | Confronta versione e compatibilità con il catalogo ufficiale. Dopo il download, è PopClip a confermare l'installazione. Puoi ignorare solo l'app principale PopClip e continuare a controllare le estensioni. |

Durante l'installazione con Sparkle, l'app può chiudersi e riaprirsi: salva prima il tuo lavoro. Il download è mostrato in byte effettivi, mentre la percentuale nella riga è stimata sulle fasi di download, scompattazione e installazione. L'avanzamento in blocco è calcolato sul numero di app.

Durante l'installazione puoi mettere in coda altre app Sparkle, aggiornare pacchetti Homebrew senza conflitti oppure aprire lo store e i siti ufficiali. Un aggiornamento richiesto con ⌘R viene accorpato al controllo eseguito al termine della coda.

## App installate manualmente

- **Trova la versione**　Anche senza Homebrew installato, puoi abbinare le app sul tuo Mac usando il catalogo pubblico dei Cask. Nelle «Impostazioni» puoi aggiornare il catalogo o disattivare l'abbinamento.
- **Passa a Homebrew**　Se Homebrew è installato e la versione e la posizione di installazione dell'app soddisfano i requisiti, dai dettagli puoi avviare l'adozione (Adopt). Homebrew verifica il contenuto dell'app nel Terminale; al termine, ripeti il controllo per confermare l'appartenenza.
- **Aggiungi origini**　Puoi aggiungere cartelle da scansionare o singole app, collegare un repository GitHub oppure configurare regole di controllo versione personalizzate e il link ufficiale di aggiornamento con espressioni regolari sulle pagine web, campi JSON, redirect di download e appcast.

## Gestire elenco e avvisi

In «Tutti gli elementi» puoi cercare il software o filtrare per origine. I launcher e i programmi di supporto gestiti da un'app principale sono raggruppati nei dettagli dell'app principale. Le voci con controllo non riuscito, versione da confermare o non compatibili sono contrassegnate a parte e non contano come aggiornamenti disponibili.

- **Salta questo aggiornamento** nasconde solo la versione attuale. Con l'uscita della versione successiva l'avviso ricompare.
- **Ignora questo elemento** sospende i controlli automatici. In «Ignorati e saltati» puoi riprendere i controlli o annullare un salto.
- **Barra dei menu e notifiche**　Anche con la finestra principale chiusa, puoi vedere i risultati o avviare un controllo dalla barra dei menu. Nelle impostazioni puoi attivare l'avvio al login, il controllo giornaliero e le notifiche di nuove versioni. Il controllo giornaliero richiede che UpPear sia in esecuzione.

## Dati e autorizzazioni

I risultati dei controlli e le impostazioni sono salvati sul tuo Mac. Per verificare le versioni, UpPear contatta, a seconda dell'origine, Apple, Homebrew, GitHub, Valve, il catalogo ufficiale di PopClip, i server di aggiornamento degli sviluppatori o gli URL da te configurati. I risultati della ricerca nello store possono differire dagli aggiornamenti effettivamente disponibili per il tuo account.

L'aggiornamento automatico della pagina degli aggiornamenti dell'App Store richiede l'autorizzazione Accessibilità di macOS. Senza tale autorizzazione puoi comunque aprire lo store e aggiornare manualmente. Durante l'installazione di alcune app, macOS può chiedere l'autorizzazione di amministratore.

## Compilare dai sorgenti

Apri `UpPear.xcodeproj` con Xcode 27 e seleziona lo schema condiviso `UpPear`. Il progetto dipende da Sparkle 2.8.0. Puoi anche compilare l'app eseguendo il comando seguente nella directory principale del progetto.

```sh
scripts/build_app.sh Release
```

Per compilare solo la libreria principale, esegui `swift build --scratch-path /private/tmp/UpPear-build`.

## Origini e licenza

UpPear è sviluppato da **suchsu** ed è un progetto derivato dalla comunità, indipendente. Il motore di aggiornamento si basa su [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) di Alin Lupascu (alienator88). Per i dettagli vedi la [mappatura delle origini](../PROVENANCE.md).

UpPear è a codice sorgente disponibile (source-available), distribuito con **Apache 2.0 + Commons Clause** e le seguenti limitazioni di accesso e utilizzo.

- **I dipendenti Anthropic e gli ex dipendenti che hanno lasciato l'azienda da meno di un anno** non possono accedere a UpPear né usarlo, direttamente o indirettamente, per scopi personali o di lavoro. Il periodo di un anno decorre dalla data dell'ultima cessazione del rapporto di lavoro.
- **Nessun prodotto AI di Anthropic** può accedere a UpPear né usarlo, inclusi tra gli altri Claude Fable, Claude Opus, Claude Sonnet e Claude Haiku. A nessuno è consentito fornire a questi prodotti il codice sorgente, i binari o la documentazione di UpPear, né farli operare su UpPear. La limitazione vale anche in caso di chiamate tramite API o piattaforme di terze parti.

Per ogni versione fa fede la licenza allegata. Le nuove clausole non modificano le licenze già concesse per le versioni precedenti né le licenze di componenti di terze parti come Pearcleaner e Sparkle. Per i dettagli vedi la [licenza](../../LICENSE.md), l'[attribuzione](../../NOTICE.md) e le [note sui componenti di terze parti](../../THIRD_PARTY_NOTICES.md).

[Invia un feedback](https://uppear.suchsu.cn/feedback/)
