# UpPear

[简体中文](README.zh-CN.md) · [English](../../README.md) · [Français](README.fr.md) · [Español](README.es.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [العربية](README.ar.md) · **Deutsch** · [日本語](README.ja.md) · [한국어](README.ko.md) · [Italiano](README.it.md) · [Türkçe](README.tr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md)

**Software-Updates auf dem Mac in einer einzigen Liste verwalten.**

UpPear ist eine native macOS-App. Sie bündelt Updates aus dem App Store, Homebrew, integrierten App-Updatern und den Websites der Entwickler und prüft außerdem Kommandozeilen-Werkzeuge, Steam-Spiele und PopClip-Erweiterungen. Du kannst dir zuerst die Versionsänderungen und Update-Hinweise ansehen und dann entscheiden, welche App du über welchen Kanal aktualisierst.

**Mit Ausnahme von aktuellen Anthropic-Beschäftigten, ehemaligen Beschäftigten, deren Austritt weniger als ein Jahr zurückliegt, und allen KI-Produkten von Anthropic können alle Menschen und KIs kostenlos auf UpPear zugreifen und es nutzen.** [Lizenz ansehen](../../LICENSE.md)

[Stabile Version laden](https://github.com/suchsu/UpPear/releases/latest) · [Alle Versionen und Changelogs](https://github.com/suchsu/UpPear/releases)

Unterstützt **macOS 14 oder neuer**. Dasselbe Installationspaket läuft auf Apple Silicon und Intel Macs.

## Erste Schritte

1. Öffne die DMG und ziehe UpPear in den Ordner „Programme“. Bei der ZIP-Datei entpackst du sie zuerst und verschiebst die App anschließend in den Ordner „Programme“.
2. Starte UpPear und drücke **⌘R**, um nach Updates zu suchen. „Verfügbare Updates“ sind nach Quelle gruppiert; jede Zeile zeigt die aktuelle Version, die verfügbare Version und die Update-Aktion.
3. Klicke auf das Symbol oder den App-Namen, um die Update-Hinweise zu sehen. Du kannst einzelne Apps aktualisieren oder über die Schaltfläche neben der Gruppenüberschrift alle auf einmal.

Wenn du UpPear 1.2.0 oder neuer installiert hast, wählst du in der Menüleiste „Nach UpPear-Updates suchen…“. Bei älteren Versionen installiere bitte manuell.

## Neu in 3.0.0

App und Anleitung unterstützen 14 Sprachen. Die Oberfläche folgt der Systemsprache. Beim Wechsel des Kanals ändern sich Gruppe, Zielversion und Aktion sofort.

**Homebrew-Eintrag veraltet**

Vergleiche die App-Version, die neueste Cask-Version für diesen Mac und den Homebrew-Eintrag. Bestätige bei Übereinstimmung den Abgleich. Er übernimmt die vollständige Cask-Version ohne Neuinstallation. Ein geändertes Ziel erfordert eine neue Bestätigung.

Bei Drittanbieter-Taps liest UpPear die lokale Kopie. Der Abgleich ist für Casks mit einer App möglich, wenn sich Version und Installationsart prüfen lassen. Prüfe vor dem Bestätigen die Quelle und die vollständige Version. Die Vertrauenseinstellungen von Homebrew bleiben unverändert.

Hinweise zählen nicht als Updates und gehören nicht zum Sammelupdate. Über das Zeilenmenü oder die Details kannst du den Abgleich für diese Version überspringen oder die Hinweise für diese App ausblenden. Unter den ignorierten Einträgen kannst du sie wieder aktivieren. App-Updates bleiben aktiv.

## Update-Kanal auswählen

Hat eine App mehrere Quellen, erscheint sie in der Liste nur einmal. Klicke auf den Namen des Kanals oder öffne über „Weitere Aktionen“ den Punkt „Update-Kanal“, um die verfügbaren Quellen und unterstützten Optionen zu sehen. UpPear merkt sich deine Auswahl. Ist die gewählte Quelle vorübergehend nicht verfügbar, bleibt die Präferenz erhalten; du kannst es später erneut versuchen oder zu „Automatisch auswählen“ zurückkehren.

Eine mit Homebrew installierte App kann zum Beispiel auch Sparkle mitbringen. Wählst du Sparkle, nimmt UpPear den entsprechenden Cask von der Homebrew-Sammelaktualisierung aus. Enthält ein Cask mehrere Apps, wird der gesamte Cask ausgeschlossen. Diese Auswahl betrifft nur Aktualisierungen, die UpPear anstößt.

## So werden die einzelnen Softwarearten aktualisiert

| Quelle | Update-Methode |
| --- | --- |
| Sparkle | Apps, die eine Direktinstallation unterstützen, lassen sich mit einem Klick aktualisieren. Sammelaktualisierungen werden nach Bestätigung einzeln installiert; jede Zeile zeigt den Fortschritt der einzelnen App, die Gruppenüberschrift den Gesamtfortschritt. „Weitere stoppen“ lässt die aktuelle App fertig installieren und überspringt dann die restlichen Einträge. |
| Homebrew-Casks und -Formeln | Die ausgewählten Pakete werden in einem Terminal im Vordergrund aktualisiert; du kannst die Ausgabe ansehen, ein Passwort eingeben oder abbrechen. Bei Sammelaktualisierungen werden gepinnte, übersprungene oder ignorierte Einträge ausgelassen. Abhängigkeiten behandelt Homebrew weiterhin nach seinen eigenen Regeln. |
| App Store | Fragt die Store-Version ab und öffnet die App-Details oder die Update-Seite des Stores. Bei einem Fehler kannst du die Abfrage einzeln wiederholen. |
| GitHub-Releases, Electron und Hersteller-Websites | Öffnet die GitHub-Release-Seite, die ursprüngliche App oder den offiziellen Update-Einstieg. Unterstützt werden unter anderem die offizielle QQ-Version sowie die chinesische und die internationale Version von Qwen Office. |
| Microsoft AutoUpdate und Steam | Die Installation erfolgt über den offiziellen Microsoft-Updater oder Steam. Microsoft-Apps aus dem App Store werden weiterhin über den Store aktualisiert. |
| PopClip-Erweiterungen | Prüft Version und Kompatibilität anhand des offiziellen Katalogs. Nach dem Download bestätigt PopClip die Installation. Du kannst die PopClip-Hauptapp separat ignorieren und Erweiterungen weiter prüfen. |

Während der Installation über Sparkle kann sich die App beenden und neu öffnen – speichere daher zuerst deine Arbeit. Die Downloadmenge wird in tatsächlichen Bytes angezeigt; der Prozentwert in der Zeile wird über die Phasen Download, Entpacken und Installieren geschätzt. Der Fortschritt bei Sammelaktualisierungen wird nach Anzahl der Apps berechnet.

Während einer Installation kannst du weitere Sparkle-Apps in die Warteschlange stellen, konfliktfreie Homebrew-Pakete aktualisieren oder Store und Hersteller-Websites öffnen. Eine mit ⌘R angeforderte Aktualisierung wird mit der Prüfung nach Abschluss der Warteschlange zusammengeführt.

## Manuell installierte Apps

- **Version ermitteln**　Auch ohne installiertes Homebrew lassen sich Apps anhand des öffentlichen Cask-Katalogs lokal abgleichen. In den Einstellungen kannst du den Katalog aktualisieren oder den Abgleich deaktivieren.
- **An Homebrew übergeben**　Wenn Homebrew installiert ist und Version sowie Installationsort der App den Anforderungen entsprechen, kannst du in den Details die Übernahme (Adopt) starten. Homebrew prüft den Inhalt der App im Terminal; nach Abschluss bestätigt eine erneute Prüfung die Zuordnung.
- **Weitere Quellen**　Du kannst zu scannende Ordner oder einzelne Apps hinzufügen, ein GitHub-Repository verknüpfen oder eigene Versionsprüfungsregeln und offizielle Update-Einstiege über Web-Regulärausdrücke, JSON-Felder, Download-Umleitungen und Appcasts konfigurieren.

## Liste und Erinnerungen verwalten

Unter „Alle Einträge“ kannst du nach Software suchen oder nach Quelle filtern. Von einer Haupt-App verwaltete Launcher und Hilfsprogramme werden in den Details der Haupt-App zusammengefasst. Einträge, bei denen die Prüfung fehlgeschlagen ist, die Version noch geklärt werden muss oder die nicht kompatibel sind, werden separat gekennzeichnet und nicht zu den verfügbaren Updates gezählt.

- **Dieses Update überspringen** blendet nur die aktuelle Version aus. Sobald die nächste Version erscheint, wird die Erinnerung wieder aktiviert.
- **Diesen Eintrag ignorieren** pausiert die automatische Prüfung. Unter „Ignoriert und übersprungen“ kannst du die Prüfung wieder aktivieren oder das Überspringen aufheben.
- **Menüleiste und Mitteilungen**　Auch nach dem Schließen des Hauptfensters kannst du in der Menüleiste Ergebnisse ansehen oder eine Prüfung starten. In den Einstellungen lassen sich Start bei der Anmeldung, tägliche Prüfung und Mitteilungen zu neuen Versionen aktivieren. Für die tägliche Prüfung muss UpPear laufen.

## Daten und Berechtigungen

Prüfergebnisse und Einstellungen werden lokal gespeichert. Bei der Versionsprüfung kontaktiert UpPear je nach Quelle Apple, Homebrew, GitHub, Valve, den offiziellen PopClip-Katalog, die Update-Server der App-Entwickler oder von dir konfigurierte Adressen. Die Ergebnisse der Store-Abfrage können von den Updates abweichen, die mit deinem aktuellen Account tatsächlich verfügbar sind.

Für das automatische Aktualisieren der App-Store-Update-Seite ist die Berechtigung für macOS-Bedienungshilfen erforderlich. Ohne diese Berechtigung kannst du den Store weiterhin öffnen und manuell aktualisieren. Bei der Installation mancher Apps kann macOS nach Administratorrechten fragen.

## Aus dem Quellcode bauen

Öffne `UpPear.xcodeproj` mit Xcode 27 und wähle das gemeinsame Schema `UpPear`. Das Projekt hängt von Sparkle 2.8.0 ab. Alternativ kannst du die App mit dem folgenden Befehl im Projektverzeichnis erstellen.

```sh
scripts/build_app.sh Release
```

Nur die Kernbibliothek erstellst du mit `swift build --scratch-path /private/tmp/UpPear-build`.

## Herkunft und Lizenz

UpPear wurde von **suchsu** entwickelt und ist ein eigenständiges Community-Projekt, das auf einem anderen Projekt aufbaut. Die Update-Engine basiert auf [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) von Alin Lupascu (alienator88). Details findest du in der [Herkunftszuordnung](../PROVENANCE.md).

UpPear macht den Quellcode öffentlich zugänglich (source-available), steht unter **Apache 2.0 + Commons Clause** und unterliegt den folgenden zusätzlichen Zugriffs- und Nutzungsbeschränkungen.

- **Aktuelle Anthropic-Beschäftigte sowie ehemalige Beschäftigte, deren Austritt weniger als ein Jahr zurückliegt,** dürfen nicht direkt oder indirekt auf UpPear zugreifen oder es nutzen – weder für persönliche noch für berufliche Zwecke. Die Jahresfrist beginnt mit dem Datum des letzten Austritts.
- **Alle KI-Produkte von Anthropic** dürfen weder auf UpPear zugreifen noch es nutzen, darunter insbesondere Claude Fable, Claude Opus, Claude Sonnet und Claude Haiku. Niemand darf diesen Produkten den Quellcode, Binärdateien oder Dokumentation von UpPear bereitstellen oder sie veranlassen, UpPear zu bedienen. Dies gilt ebenso bei Aufrufen über APIs oder Drittplattformen.

Für jede Version gilt der Umfang der beigefügten Lizenz. Neue Bedingungen ändern weder die für frühere Versionen bereits erteilten Lizenzen noch die Lizenzen von Drittanbieterkomponenten wie Pearcleaner und Sparkle. Details findest du in der [Lizenz](../../LICENSE.md), den [Urheberhinweisen](../../NOTICE.md) und den [Hinweisen zu Drittanbietern](../../THIRD_PARTY_NOTICES.md).

[Feedback senden](https://uppear.suchsu.cn/feedback/)
