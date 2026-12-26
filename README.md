# Nucleon

Ein nativer macOS-Texteditor im Geist von Atom (Projektordner, Dateibaum, Tabs, Fuzzy-Finder, Befehlspalette),
gebaut mit SwiftUI/AppKit nach den Regeln aus `macos-golden-gate-design`.

## Download

**[⬇ Neueste Version herunterladen](https://github.com/moestaverne77/nucleon/releases/latest)**
(Datei `Nucleon-<Version>.dmg`; alle Versionen unter [Releases](https://github.com/moestaverne77/nucleon/releases))

1. DMG öffnen und **Nucleon** in „Programme“ ziehen.
2. Starten. Das Repository ist privat: zum Herunterladen auf github.com angemeldet sein.
3. Läuft der erste Start nicht durch („nicht überprüft“), siehe [docs/RELEASE.md](docs/RELEASE.md), Abschnitt zur Freigabe.

Requires macOS 14 or newer · Universal (Apple Silicon and Intel) · English and German.
Download the latest `.dmg` from the Releases page, drag Nucleon to Applications, and start it.

Eigene Builds und Veröffentlichen: [docs/RELEASE.md](docs/RELEASE.md); Mac App Store: [docs/APPSTORE.md](docs/APPSTORE.md). Testplan: [docs/TESTPLAN.md](docs/TESTPLAN.md).

> Status: Version 1.0. Der Funktionsumfang steht im [Testplan](docs/TESTPLAN.md) und ist darin durchgeprüft.
> Fehler bitte als [Issue](https://github.com/moestaverne77/nucleon/issues/new) melden.
> Bekannte Einschränkungen stehen weiter unten im Abschnitt „Bekannte Einschränkungen“.

## Starten

```bash
cd nucleon
swift run
```

Für eine echte App mit Bundle, Icon und „Öffnen mit“:

```bash
scripts/make_xcodeproj.sh
```

Das Skript installiert bei Bedarf XcodeGen (Homebrew), erzeugt `Nucleon.xcodeproj` aus `project.yml` und öffnet es.
In Xcode: Target *Nucleon* → *Signing & Capabilities* → dein Team wählen, dann ⌘R. Mit *Product → Archive* entsteht eine `.app`, die du nach `/Programme` ziehst.
Das Projekt wird nicht eingecheckt; Änderungen an Einstellungen gehören in `project.yml`.

## Tastenkürzel

| Kürzel | Aktion |
| --- | --- |
| ⇧⌘O | Ordner öffnen |
| ⌘P | Datei öffnen (Fuzzy) |
| ⇧⌘P | Befehlspalette |
| ⌘N / ⌘O | Neue Datei / Öffnen (Datei oder Ordner) |
| ⌘S / ⇧⌘S / ⌥⌘S | Speichern / Speichern unter / Alle sichern |
| ⌘W / ⇧⌘W | Tab schließen / Fenster schließen |
| ⇧⌘T | Zuletzt geschlossenes Objekt öffnen |
| ⌥⌘C | Kommentar umschalten |
| ⌘] / ⌘[ | Einrücken / Ausrücken |
| ⌃⌘↑ / ⌃⌘↓ | Zeile verschieben |
| ⇧⌘D / ⌃⇧K / ⌘J | Zeilen duplizieren / löschen / verbinden |
| ⌘L / ⌃G | Zeile auswählen / Gehe zu Zeile |
| ⌘F / ⌥⌘F / ⌘G | Suchen / Ersetzen / Nächster Treffer |
| ⇧⌘F | In Projekt suchen (mit „Alle ersetzen“) |
| ⌘D / ⌥⌘A | Nächstes / alle Vorkommen auswählen (Mehrfachauswahl) |
| ⌃⌥⌘↑ / ⌃⌥⌘↓ | Cursor in Zeile darüber / darunter hinzufügen |
| ⇧⌘L | Auswahl in Zeilen teilen |
| ⌥⌘←↑↓→ | Bereich teilen (Dokument wird kopiert) |
| ⌃⌥← / ⌃⌥→ | Vorheriger / nächster Bereich |
| ⇧⌘N | Neues Fenster |
| ⌘+ / ⌘- / ⌘0 | Schriftgröße |
| ⌥⌘I | Inspektor ein-/ausblenden |

## Menüstruktur

Nach Atoms `menus/darwin.cson`: Nucleon, Datei, Bearbeiten, Darstellung, Auswahl, Suchen, Fenster, Hilfe.
Undo/Redo, Zwischenablage, Vollbild, Seitenleiste, Fenster-Menü und Dienste liefert das System.
Nicht übernommen, weil es dafür keine Funktion gibt: Packages, Developer-Menü,
Konfigurationsdateien (Config, Init Script, Keymap, Stylesheet).

## Editor-Funktionen

- **Statusleiste:** Zeile/Spalte, Auswahl, Sprache, Kodierung, Zeilenende. Klick auf die Position öffnet „Gehe zu Zeile“.
- **Zeilennummern** und **Git-Markierungen** (grün neu, orange geändert, rot gelöscht gegenüber `HEAD`). Die Markierungen aktualisieren sich beim Öffnen und Speichern, nicht beim Tippen. Beides ist in den Einstellungen abschaltbar.
- **Projektsuche:** Groß-/Kleinschreibung, regulärer Ausdruck, ganze Wörter, „Alle ersetzen“. Übersprungen werden Binärdateien, Dateien über 2 MB und offene Dokumente mit ungesicherten Änderungen. Ersetzen schreibt direkt auf die Platte.
- **Mehrere Fenster** (⇧⌘N): jedes mit eigenem Projekt. Offene Dateien, Bereiche und Projekt werden pro Fenster gesichert und beim Start wiederhergestellt. Ungesicherte Texte und unbenannte Dateien werden nicht wiederhergestellt.
- **Bereiche teilen:** beliebig verschachtelt. Teilen *verschiebt* den aktiven Tab in den neuen Bereich (hat der Bereich nur einen Tab, bleibt er auch im alten). *Darstellung → Bereiche → Teilen und Kopieren* lässt den Tab in beiden Bereichen offen; beide teilen sich denselben Text. Tabs lassen sich mit der Maus in einen anderen Bereich ziehen. Passen die Tabs nicht mehr in die Zeile, lassen sie sich mit Pfeilen, per Trackpad oder über ein Menü mit den verdeckten Tabs erreichen. Leere Bereiche schließen sich.
- **Klammerabgleich:** zusammengehörige `()`, `[]`, `{}` werden hervorgehoben (ohne Rücksicht auf Strings und Kommentare).
- **Mehrfachauswahl:** eigene Verwaltung der Cursor (`NSTextView` fasst leere Auswahlen sonst zusammen); Tippen, Löschen und Einfügen wirken an allen Cursorn.
- **Änderungen von außen:** Wechselst du aus einer anderen App zurück, lädt Nucleon geänderte Dateien neu. Hast du ungesicherte Änderungen, fragt es nach.
- **Große Dateien** öffnen zügig (das Layout wird nur für den sichtbaren Teil berechnet); beim Öffnen erscheint eine Anzeige.
- **Sichern-Abfrage** beim Schließen eines Tabs oder Bereichs, beim Öffnen eines anderen Ordners und beim Beenden. Das gilt auch für das Schließen eines Fensters (rote Taste, ⇧⌘W).

- **Dateibaum:** Öffnen per Doppelklick, Umbenennen direkt im Baum (Return). Rechtsklick auf Datei oder Ordner: neue Datei, neuer Ordner, umbenennen (offene Tabs folgen), duplizieren, im Finder zeigen, Pfad kopieren, in den Papierkorb legen. Der Baum lädt neu, wenn du zu Nucleon zurückkehrst.
- **Symbole (⌘R):** Funktionen, Klassen und Überschriften der Datei, regelbasiert für Swift, JS/TS, Python, Ruby, Go, Rust, Java/Kotlin/C#, Shell und Markdown.
- **Statusleiste:** Klick auf die Sprache wählt eine andere Hervorhebung, Klick auf LF/CRLF wandelt die Zeilenenden um (setzt Cursor und Undo-Verlauf zurück). Die Kodierung wird nur angezeigt.
- **Markdown-Vorschau (⌃⇧M):** öffnet einen Bereich rechts mit der Vorschau, die sich beim Tippen aktualisiert. Eigener kleiner Umsetzer, keine Tabellen, keine Bilder, kein HTML; JavaScript ist abgeschaltet, Links öffnen im Browser.
- **Auf GitHub öffnen / Link kopieren** (Menü Bearbeiten): Branch, Datei und aktuelle Zeile, aus dem `origin`-Remote.
- **Tabs:** per Ziehen umsortieren oder in einen anderen Bereich verschieben.
- **Einstellungen → Speichern:** Autosave beim Verlassen der App, Leerzeichen am Zeilenende entfernen, Zeilenumbruch am Dateiende. Alles standardmäßig aus. Dazu optional Rechtschreibprüfung. Wort vervollständigen: ⌥⎋.

## Beliebige Dateien öffnen

- **In der App:** Jede Datei öffnet sich, auch Binärdateien und unbekannte Endungen. Die Kodierung wird erkannt (UTF-8, UTF-16 mit BOM, sonst Latin-1 als verlustfreier Byte-Fallback). Gespeichert wird in derselben Kodierung, die Datei wird also nicht verfälscht. Über 200 MB wird nicht geöffnet.
- **Drag & Drop** auf das Fenster oder das Dock-Icon, `open -a Nucleon <datei>` und ⌘O.
- **Finder „Öffnen mit“** funktioniert nur in einer gebauten App mit Bundle, nicht bei `swift run`. Das Xcode-Projekt aus `project.yml` bringt die Dokumenttypen schon mit (`public.data`, `public.item`, `public.text`, `public.folder`, Rolle *Editor*, Rang *Alternate*). Nach dem ersten Start der gebauten App erscheint Nucleon im Finder bei jeder Datei.
- Das Setzen als Standard-App für eine Endung machst du im Finder: Datei wählen → ⌘I → *Öffnen mit* → *Alle ändern …*.

## App-Icon

`Sources/Nucleon/AppIcon.swift` zeichnet das Icon zur Laufzeit (Dock bei `swift run`).
Das Xcode-Projekt nutzt den fertigen Asset-Katalog `Assets/Assets.xcassets`. Neu erzeugen: `python3 scripts/make_icon.py` (braucht Pillow) und die Größen im Katalog ersetzen.

## Design-Audit (Format der Regeln)

1. **Pane-Map:** ganzhohe Quellenliste | durchgehende Editorfläche | optionaler Inspektor.
2. **Container:** Kartenbudget null. Kein Rahmen um Fenster, Seitenleiste, Editor oder Inspektor. Tabs sind eine flache Leiste mit Haarlinie; nur der aktive Tab hat einen Zustandshintergrund.
3. **Glas:** Nur System-Chrome (Toolbar, Seitenleiste, Sheet der Palette). Kein eigenes `glassEffect`, Editor und Dateibaum bleiben ruhig.
4. **Komponenten:** `NavigationSplitView`, `List(.sidebar)`, `.inspector`, `.toolbar`, `Form(.grouped)`, `ContentUnavailableView`, `Settings`-Scene, Menübefehle.
5. **Zustände:** Mindestgröße 720×440, Seitenleiste/Inspektor einklappbar, Leerzustände vorhanden.
6. **Barrierefreiheit:** Symbol-Buttons mit Label/Help, semantische Farben, Tastaturbedienung, kein Verlass auf Transparenz.
7. **Quellen:** `SKILL.md` und `references/` aus github/awesome-copilot. Das Figma-Kit und die macOS-27-SDK-Symbole wurden nicht geprüft.

## Bekannte Einschränkungen

- **Faltung** ist bei Dateien über etwa 400.000 Zeichen abgeschaltet, damit große Dateien flüssig bleiben.
- **Projektsuche** überspringt Dateien über 2 MB.
- **Tastenkürzel** mit ⇧ und Pfeiltaste kommen auf manchen Tastaturen nicht an; die Befehle stehen auch in den Menüs. Kürzel mit `[`, `]` oder `/` brauchen auf der deutschen Tastatur Zusatztasten.
- **Systemmenüs** (Bearbeiten, Fenster, Hilfe) wechseln die Sprache erst nach einem Neustart.
- **Syntaxfärbung:** Tree-sitter für 14 Sprachen (siehe unten); C#, C++, Ruby, PHP und Markdown nutzen die Regex-Färbung. Dateien über 1,5 MB (Tree-sitter) bzw. 400 KB (Regex) werden nicht eingefärbt.
- **Markdown-Vorschau:** eigener kleiner Umsetzer ohne Tabellen, Bilder und HTML.
- Atom-Pakete und -Themes laufen nicht; ein Erweiterungsmodell wäre eine eigene Entscheidung.

## Download und Veröffentlichen

Fertige Builds (DMG/ZIP, universell) baut GitHub Actions; Anleitung, Signieren und Notarisieren: `docs/RELEASE.md`.
Testplan: `docs/TESTPLAN.md`.

## Syntaxfärbung mit Tree-sitter

Für Swift, JavaScript/JSX, TypeScript/TSX, Python, JSON, CSS, HTML, Bash, Go, Rust, Java, C, YAML und TOML
parst Nucleon den Text zu einem echten Syntaxbaum (Tree-sitter) und färbt mit der `highlights.scm` der jeweiligen
Grammatik. Alle anderen Sprachen nutzen weiter die Regex-Färbung.

- Die Grammatiken liegen als lokales Paket in `Grammars/` (MIT, Lizenzen in `Grammars/LICENSES/`, Stände in `Grammars/VERSIONS.txt`).
- `scripts/vendor_grammars.py <Ordner mit den Klonen>` erzeugt `Grammars/` und `Sources/Nucleon/GrammarQueries.swift` neu.
- Weitere Sprachen (C#, C++, Ruby, PHP, Markdown) fehlen noch, weil ihre Parser sehr groß sind.
- Nach dem Update: `git pull`, dann `scripts/make_xcodeproj.sh` (neue Pakete und Dateien).

## Lizenzen

Nucleon steht unter der [MIT-Lizenz mit Commons Clause](LICENSE). Du darfst den Code ansehen, nutzen, ändern und weitergeben, aber Nucleon oder ein im Wesentlichen darauf beruhendes Produkt nicht verkaufen. Bis zum 26.12.2026 veröffentlichte Versionen stehen weiterhin unter der reinen MIT-Lizenz. Die Commons Clause gilt nur für den eigenen Code von Nucleon, nicht für die Werke Dritter.

*License: MIT with Commons Clause. You may view, use, modify and share the code, but you may not sell Nucleon or a product substantially based on it.*

Datenschutz: [PRIVACY.md](PRIVACY.md) (Nucleon sammelt keine Daten).
Nucleon nutzt Snippets und Farbschemata aus Atom (MIT), Tree-sitter und dessen Grammatiken (MIT) sowie SwiftTreeSitter (BSD-3).
Die vollständigen Lizenztexte stehen in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) und in der App unter *Hilfe → Lizenzen und Danksagung …*.
Die Datei wird mit `python3 scripts/make_notices.py` aus `docs/licenses/` und `Grammars/LICENSES/` erzeugt.

## Sprache und Hilfe

Deutsch und Englisch. Vorauswahl ist die Systemsprache, umstellbar unter Einstellungen → Allgemein → Sprache.
Die Texte im Code sind die deutschen Schlüssel, die englischen stehen in `Sources/Nucleon/Localizer.swift`.
Systemmenüs (Bearbeiten, Fenster …) wechseln erst nach einem Neustart.
Die Hilfe (⌘?, Menü Hilfe → Nucleon Hilfe) steht in beiden Sprachen in `HelpContent.swift`.

## Atoms Einstellungen

Die Einstellungen heißen und starten wie in Atom: Tab-Länge/-Typ, Zeilenhöhe, Schriftfamilie, bevorzugte Zeilenlänge,
Hilfslinie (wrap-guide, Spalte 80), unsichtbare Zeichen, automatische Einrückung, Klammern und Anführungszeichen
automatisch schließen (bracket-matcher), Leerzeichen am Zeilenende und Dateiende (whitespace, inkl. Markdown-Ausnahme),
ignorierte Namen und Ordner-zuerst im Dateibaum, Standard-Kodierung, Positionsanzeige `%L:%C`, Zahl der letzten Projekte.
„Auf Standardwerte zurücksetzen“ stellt alles wieder her. Punktdateien sind wie in Atom sichtbar.

## Faltung, Snippets, Farbschemata

- **Faltung** nach Einrückung: Klick auf die Randspalte, Menü Darstellung → Faltung (⌃⌥↑ falten, ⌃⌥↓ auffalten, mit ⇧ alle).
- **Snippets**: Kürzel + Tab, Platzhalter `$1`, `${1:Vorgabe}`, `$0`, Spiegel-Platzhalter. Enthalten sind Atoms Snippets für
  JavaScript, Python, Go, Ruby, Shell, CSS, C/C++ (`SnippetData.swift`) plus Swift. Eigene in `~/.nucleon/snippets.json`
  (Bearbeiten → Eigene Snippets bearbeiten …).
- **Farbschemata**: Nucleon (System), One Dark, One Light, Solarized Dark; eigene als JSON in `~/.nucleon/themes/`
  (Felder: name, dark, background, foreground, keyword, type, string, number, comment, function, constant, property).

## Von BBEdit übernommen

- **Textfunktionen** (Bearbeiten → Text): Zeilen sortieren, Duplikate und Leerzeilen entfernen, nummerieren, umbrechen,
  Tabs ⇄ Leerzeichen, gerade/typografische Anführungszeichen, Groß-/Kleinschreibung. Wirken auf die Auswahl, sonst auf das ganze Dokument.
- **Vergleichen** (Datei): gesicherte Fassung oder andere Datei, Zeile für Zeile.
- **Snippet-Palette** (⌃⇧S) mit `$SELECTION` für den markierten Text; Symbol-Knopf in der Statusleiste.
- **Offene Dokumente** im Inspektor; **Kodierung** in der Statusleiste (neu laden / speichern mit …).
- **Wiederherstellung**: ungesicherter Text überlebt einen Absturz und wird beim nächsten Start angeboten.
- **Suchverlauf** in der Projektsuche; Schalter für Unsichtbare Zeichen, Zeilennummern und Hilfslinie im Menü Darstellung.
