# Nucleon – Testplan

Vorbereitung (einmalig):

```bash
cd ~/nucleon
git pull
scripts/make_xcodeproj.sh
scripts/make_testdata.sh          # legt ~/NucleonTest an
```

Dann in Xcode bauen und starten. Alle Dateien für den Test liegen in `~/NucleonTest`:
`code/` (Beispieldateien), `project/` (Git-Projekt mit Änderung, ignorierten Namen und Punktdateien),
`eigenes-theme.json` (Farbschema).

**So arbeitest du den Plan ab:** Jeder Punkt hat eine Nummer, eine Aktion und das erwartete Ergebnis. Hake ab, was stimmt.
Bei Abweichungen schreib mir **nur die Nummer und was du stattdessen siehst** (Screenshot hilft), z. B. „F3: Pfeil fehlt“.
Bei Abstürzen oder Fehlermeldungen in Xcode bitte den Text aus der Konsole dazu.

Vor dem Start unter Einstellungen → Allgemein „Auf Standardwerte zurücksetzen“ drücken, damit alle Tests mit den Vorgaben beginnen.

---

## A. Start, Fenster, Dateien

- [ ] **A1** App starten. *Erwartet:* ein Fenster mit leerer Seitenleiste („Kein Ordner“), leerem Editorbereich, keiner Fehlermeldung.
- [ ] **A2** ⌘O, `code/sample.swift` wählen. *Erwartet:* Datei öffnet sich als Tab, Zeilennummern links, Statusleiste unten.
- [ ] **A3** ⇧⌘O, Ordner `project` wählen. *Erwartet:* Dateibaum mit `src`, `zzz-ordner`, `aaa.txt`, `.hidden-file`; Ordner stehen vor Dateien; **nicht** sichtbar: `node_modules`, `.git`, `.DS_Store`.
- [ ] **A4** ⌘P, „main“ tippen, Enter. *Erwartet:* `src/main.swift` öffnet sich.
- [ ] **A5** ⌘N. *Erwartet:* neuer Tab „Unbenannt“ (englisch: „Untitled“).
- [ ] **A6** Datei aus dem Finder auf das Fenster ziehen. *Erwartet:* sie öffnet sich als Tab.
- [ ] **A7** Rechtsklick im Dateibaum auf `aaa.txt`: Umbenennen (Name wird direkt in der Zeile bearbeitet; auch mit Return bei markierter Datei), Duplizieren, Im Finder zeigen, Pfad kopieren. *Erwartet:* alle vier funktionieren; Duplikat heißt „aaa Kopie.txt“.
- [ ] **A8** Rechtsklick → In den Papierkorb legen (nur das Duplikat). *Erwartet:* es verschwindet aus dem Baum.
- [ ] **A9** `code/zu-gross.bin` öffnen. *Erwartet:* Fehlermeldung „größer als 200 MB“, kein Absturz.
- [ ] **A10** ⇧⌘N. *Erwartet:* zweites Fenster mit eigenem leerem Projekt. Zum Schluss beide Fenster schließen (Test C6 beachten).
- [ ] **A11** Datei → Projekt erneut öffnen. *Erwartet:* `project` steht in der Liste und öffnet sich.

## B. Syntaxfärbung

Öffne jede Datei aus `code/` und prüfe: Kommentare grau, Strings rot, Zahlen blau, Schlüsselwörter rosa, Typen lila.

- [ ] **B1** `sample.swift` – Schlüsselwörter, Typen, Strings, Kommentar farbig.
- [ ] **B2** `sample.js`, `sample.py`, `sample.go`, `sample.rs`, `sample.c`, `sample.sh` – jeweils sinnvoll gefärbt (Tree-sitter: auch Funktionen türkis, Konstanten orange).
- [ ] **B3** `sample.json`, `sample.yml`, `sample.toml`, `sample.css`, `sample.html` – Schlüssel und Werte unterscheiden sich in der Farbe.
- [ ] **B4** `sample.cfg` – `[general]` lila, Schlüssel indigo, Kommentare (`#`, `;`) grau.
- [ ] **B5** `sample.md` – wird als Markdown erkannt; ⌃⇧M zeigt die Vorschau (fett, kursiv, Liste, Zitat, Codeblock), nochmals ⌃⇧M zurück.
- [ ] **B6** `sample.unknown` – Klartext, keine Farben. Statusleiste → Sprache → „C“. *Erwartet:* jetzt gefärbt; „Automatisch nach Dateiendung“ setzt zurück.
- [ ] **B7** `big.js` (2,5 MB) – öffnet ohne Hängen, **nicht** per Tree-sitter gefärbt (Regex-Färbung oder keine); Tippen bleibt flüssig.
- [ ] **B8** Tippe in `sample.js` mitten in eine Funktion. *Erwartet:* Färbung folgt nach kurzer Pause, kein Flackern.

## C. Speichern, Schließen, Wiederherstellung

- [ ] **C1** In einer Datei etwas tippen. *Erwartet:* Punkt am Tab, ⌘S entfernt ihn.
- [ ] **C2** `trailing.txt` öffnen, ⌘S, wieder laden (schließen, öffnen). *Erwartet (Vorgaben an):* Leerzeichen am Zeilenende entfernt, Zeilenumbruch am Dateiende ergänzt.
- [ ] **C3** `trailing.md` ebenso. *Erwartet:* die zwei Leerzeichen hinter „harter Umbruch“ bleiben, die drei hinter „noch eine Zeile“ ebenfalls (≥ 2 Leerzeichen).
- [ ] **C4** In einer geänderten Datei ⌘W. *Erwartet:* Rückfrage Sichern / Nicht sichern / Abbrechen; Abbrechen lässt den Tab offen.
- [ ] **C5** Zwei Dateien ändern, ⌘Q. *Erwartet:* Rückfrage „2 Dokumente haben ungesicherte Änderungen“.
- [ ] **C6** Fenster mit ungesicherten Änderungen per roter Taste schließen. *Erwartet:* dieselbe Rückfrage.
- [ ] **C7** Beim Beenden „Nicht sichern“, dann neu starten. *Erwartet:* **keine** Wiederherstellungsfrage.
- [ ] **C8 (Absturz-Test)** ⌘N, „Rettungstext“ tippen, 3 Sekunden warten, in Xcode auf Stop (■) drücken. Neu starten. *Erwartet:* Dialog „1 ungesichertes Dokument wiederherstellen?“; „Wiederherstellen“ zeigt den Text in einem neuen Tab, ungesichert (Punkt).
- [ ] **C9** Wie C8, aber mit einer geöffneten Datei (`aaa.txt` ändern, nicht sichern, Stop). *Erwartet:* nach Wiederherstellen steht der geänderte Text in `aaa.txt`, Punkt am Tab.
- [ ] **C10** Wie C8, aber „Verwerfen“. *Erwartet:* nichts kommt zurück, nächster Start ohne Frage.
- [ ] **C11** Einstellungen → Speichern → „Automatisch sichern …“ an, Datei ändern, zu einer anderen App wechseln. *Erwartet:* Punkt verschwindet (gesichert).

## D. Bereiche und Tabs

- [ ] **D1** Zwei Dateien öffnen, ⌥⌘→. *Erwartet:* Editor teilt sich, aktiver Tab wandert nach rechts, links bleibt der andere.
- [ ] **D2** Bei nur einem Tab ⌥⌘↓. *Erwartet:* Kopie derselben Datei unten; Tippen im einen Bereich erscheint sofort im anderen.
- [ ] **D3** ⌃⌥→ / ⌃⌥←. *Erwartet:* Fokus wechselt zwischen den Bereichen.
- [ ] **D4** Tab auf die Tab-Leiste des anderen Bereichs ziehen. *Erwartet:* er wandert hinüber.
- [ ] **D5** Tabs innerhalb einer Leiste umsortieren. *Erwartet:* Reihenfolge ändert sich.
- [ ] **D6** 15 Dateien öffnen (⌘P). *Erwartet:* Tab-Leiste läuft nicht über; rechts ein Menü mit allen Tabs.
- [ ] **D7** Datei → Bereich schließen. *Erwartet:* Bereich verschwindet, Tabs bleiben nicht verloren.
- [ ] **D8** Fenster schließen und neu öffnen (⌘W bis nichts offen, App neu starten ohne Beenden-Dialog). *Erwartet:* Fensterzustand (Ordner, Tabs) wird wiederhergestellt.

## E. Bearbeiten

- [ ] **E1** `sample.js`: ⌘D auf „name“ mehrmals, dann tippen. *Erwartet:* alle markierten Vorkommen ändern sich gleichzeitig; ⌥⌘A wählt alle.
- [ ] **E2** ⌃⌥⌘↓ / ⌃⌥⌘↑. *Erwartet:* weiterer Cursor darunter/darüber.
- [ ] **E3** ⌃⌘↑ / ↓ verschiebt eine Zeile, ⇧⌘D dupliziert, ⌃⇧K löscht, ⌘J verbindet Zeilen.
- [ ] **E4** ⌥⌘C in `sample.js` (`//`), in `sample.py` (`#`), in `sample.cfg` (kein Eintrag, Menü ausgegraut).
- [ ] **E5** `tabs.txt`/`spaces.txt`: mehrere Zeilen markieren, Tab / ⇧Tab. *Erwartet:* alle markierten Zeilen werden ein- bzw. ausgerückt.
- [ ] **E6** Tab in einer leeren Zeile (Vorgabe: Leerzeichen, Tab-Länge 2). *Erwartet:* zwei Leerzeichen bzw. bis zur nächsten Tabstopp-Spalte.
- [ ] **E7** In `tabs.txt` Tab drücken. *Erwartet (Tab-Typ „Automatisch“):* es wird ein Tabulator eingefügt (die Datei nutzt Tabs).
- [ ] **E8** Neue Datei: `(` tippen. *Erwartet:* `()` mit Cursor dazwischen; `)` tippen überspringt; Rücktaste löscht beide.
- [ ] **E9** Text markieren, `[` tippen. *Erwartet:* Auswahl wird in `[ ]` gefasst.
- [ ] **E10** `"` tippen. *Erwartet:* `""`; direkt nach einem Buchstaben (z. B. `don"`) kein Paar.
- [ ] **E11** `{` tippen, Enter. *Erwartet:* zwei Zeilen, Cursor eingerückt in der Mitte, `}` auf eigener Zeile.
- [ ] **E12** Zeile mit Einrückung, Enter. *Erwartet:* neue Zeile übernimmt die Einrückung.
- [ ] **E13** Klammerabgleich: Cursor hinter `)` in `sample.js`. *Erwartet:* Gegenstück gelb hinterlegt.
- [ ] **E14** ⌥⎋ nach „Hal“ in einer Datei, die „Hallo“ enthält. *Erwartet:* Vervollständigung.
- [ ] **E15** ⌘Z / ⇧⌘Z nach Klammer-Automatik und Einrücken. *Erwartet:* Rückgängig funktioniert ohne Reste.

## F. Faltung

`code/sample.swift`, `code/sample.py`, `code/sample.js`:

- [ ] **F1** Maus über die Randspalte einer Zeile mit Block darunter (z. B. `struct Person` ). *Erwartet:* ▾ erscheint.
- [ ] **F2** Klick auf ▾. *Erwartet:* Block verschwindet, Zeile endet mit „⋯“, in der Randspalte steht ▸; Zeilennummern springen.
- [ ] **F3** Klick auf ▸. *Erwartet:* Block erscheint wieder.
- [ ] **F4** Cursor in den Block, ⌃⌥↑. *Erwartet:* innerster Block faltet; ⌃⌥↓ faltet auf.
- [ ] **F5** ⌃⌥⇧↑ (alle falten), ⌃⌥⇧↓ (alle auffalten).
- [ ] **F6** Darstellung → Faltung → „Ebene 2 falten“. *Erwartet:* nur Blöcke der zweiten Tiefe falten.
- [ ] **F7** Gefalteten Block, dann *davor* Text tippen. *Erwartet:* Faltung bleibt an der richtigen Stelle.
- [ ] **F8** Mitten in einen gefalteten Block hinein arbeiten (Suche, die dort trifft). *Erwartet:* kein Absturz; Faltung wird aufgehoben oder Cursor steht in der Kopfzeile.

## G. Snippets

- [ ] **G1** `sample.js`: neue Zeile, `for` tippen, Tab. *Erwartet:* Schleife wird eingefügt, `array` markiert; Tab springt zu `i`, dann in den Rumpf; Spiegel (`i`, `array`) aktualisieren sich nach Tab.
- [ ] **G2** `sample.py`: `def`+Tab bzw. `im`+Tab (Atom-Snippet „Import“). *Erwartet:* Text mit Platzhalter.
- [ ] **G3** `sample.swift`: `guard`+Tab, `func`+Tab (eingebaute Swift-Snippets).
- [ ] **G4** ⌃⇧S. *Erwartet:* Palette mit Snippets der Sprache; Suche „for“; Enter fügt ein.
- [ ] **G6** Bearbeiten → Eigene Snippets bearbeiten … *Erwartet:* `~/.nucleon/snippets.json` mit Vorlage öffnet sich. Ändere `todo` → Neue Datei, `todo`+Tab. *Erwartet:* `// TODO: …`.
- [ ] **G7** Eigenes Snippet mit `$SELECTION` anlegen (z. B. `{ "name": "Rahmen", "prefix": "rahmen", "body": "/* $SELECTION */" }` unter `"*"`), Text markieren, ⌃⇧S, „Rahmen“ wählen. *Erwartet:* die Auswahl steht in `/* … */`.
- [ ] **G8** Esc oder Mausklick während eines Snippets. *Erwartet:* Sitzung endet, Tab fügt wieder Leerzeichen ein.

## H. Suchen

- [ ] **H1** ⌘F im Editor, „Hallo“ suchen. *Erwartet:* Suchleiste, Treffer hervorgehoben; ⌘G / ⇧⌘G springt.
- [ ] **H2** ⌘F. *Erwartet:* Suchleiste mit Ersetzen-Feld darunter, sofort; ⌥⌘F zeigt dasselbe.
- [ ] **H3** ⇧⌘F (Projekt `project` offen), „let“ eingeben. *Erwartet:* Treffer aus `src/main.swift`, nach Dateien gruppiert, **nicht** aus `node_modules`; Klick öffnet an der Zeile.
- [ ] **H4** Optionen Aa, .*, Wort ausprobieren (`l.t` mit .* ). *Erwartet:* Treffer ändern sich passend.
- [ ] **H5** „Ersetzen durch“ + „Alle ersetzen“ (nur auf Kopie testen). *Erwartet:* Rückfrage, Dateien ändern sich, offene Tabs aktualisieren sich.
- [ ] **H6** Uhr-Symbol im Suchfeld. *Erwartet:* frühere Suchbegriffe; „Verlauf löschen“ leert.
- [ ] **H7** ⌃G, „5“. *Erwartet:* springt zu Zeile 5. Klick auf die Positionsanzeige macht dasselbe.
- [ ] **H8** ⌘R in `sample.swift`. *Erwartet:* Liste mit `Person`, `greet`; Enter springt.

## I. Text, Vergleich, Kodierung

- [ ] **I1** `unsorted.txt`: Bearbeiten → Text → Zeilen sortieren → Aufsteigend. *Erwartet:* alphabetisch, „2 Eintrag“ vor „10 Eintrag“ (natürliche Sortierung); Absteigend und Umkehren ebenso.
- [ ] **I2** Doppelte Zeilen entfernen → „banane“ nur noch einmal. Leerzeilen entfernen → keine Leerzeilen. Zeilen nummerieren → „1  …“.
- [ ] **I3** `long.txt`: Text umbrechen. *Erwartet:* Zeilen ≤ 80 Zeichen, Absätze bleiben getrennt.
- [ ] **I4** `spaces.txt`: „Einrückung in Tabs“. `tabs.txt`: „Tabs in Leerzeichen“. *Erwartet:* jeweils umgewandelt.
- [ ] **I5** `quotes.txt`: „Typografische Anführungszeichen“ → „…“ (Deutsch) bzw. “…” (Englisch), Apostroph ’. Dann „Gerade Anführungszeichen“ → zurück.
- [ ] **I6** Mit Auswahl nur auf markierte Zeilen, ohne Auswahl auf das ganze Dokument.
- [ ] **I7** `diff-a.txt` öffnen, Datei → „Mit Datei vergleichen …“ → `diff-b.txt`. *Erwartet:* Sheet: „zwei“ rot/„zwei geändert“ grün, „vier“ rot, „neu“ grün, „sechs“ grün; Schalter „Nur Änderungen“ funktioniert.
- [ ] **I8** In `sample.js` tippen (nicht sichern), Datei → „Mit gesicherter Fassung vergleichen“. *Erwartet:* nur deine Änderung.
- [ ] **I9** Ohne Änderungen derselbe Befehl. *Erwartet:* „Keine Unterschiede“.
- [ ] **I10** `latin1.txt` öffnen. *Erwartet:* Statusleiste zeigt Latin-1, Umlaute stimmen.
- [ ] **I11** `utf16.txt` öffnen. *Erwartet:* UTF-16, Umlaute stimmen.
- [ ] **I12** Statusleiste → Kodierung → „Neu laden mit UTF-8“ bei `latin1.txt`. *Erwartet:* Fehlermeldung oder Zeichensalat statt Absturz; „Neu laden mit Western (ISO 8859-1)“ stellt es wieder her.
- [ ] **I13** `crlf.txt`: Statusleiste zeigt CRLF; Menü → LF wandelt um (Punkt am Tab).
- [ ] **I14** Dateigröße unten: bei `sample.swift` etwa „310 Byte“; tippen ändert den Wert.

## J. Git

Projekt `project` öffnen, `src/main.swift` öffnen:

- [ ] **J1** *Erwartet:* Randspalte: grün (neue Zeile), orange (geänderte Zeile).
- [ ] **J2** Datei → Bearbeiten → „Auf GitHub öffnen“. *Erwartet:* kein Absturz; Meldung „Kein GitHub-Repository“ (das Testprojekt hat keinen Remote).
- [ ] **J3** Einstellungen → Editor → „Git-Änderungen in der Randspalte“ aus. *Erwartet:* Markierungen verschwinden.

## K. Einstellungen

Einstellungen mit ⌘, öffnen. Jede Änderung wirkt sofort im offenen Editor.

- [ ] **K1** Schriftgröße 20 → Text größer, Zeilennummern passen mit.
- [ ] **K2** Schriftfamilie „Menlo“ eintragen → andere Schrift. Unsinn eintragen → Systemschrift bleibt.
- [ ] **K3** Zeilenhöhe 1,0 / 2,0 → Abstand ändert sich, Text sitzt in der Zeile.
- [ ] **K4** Tab-Länge 4 mit `tabs.txt` → Tab-Breite ändert sich.
- [ ] **K5** Tab-Typ „Tabulatoren“ in leerer Datei, Tab drücken → Tabulator; „Leerzeichen“ → Leerzeichen.
- [ ] **K6** Zeilen umbrechen aus → horizontaler Scroller; an → Umbruch am Fensterrand.
- [ ] **K7** „Bei bevorzugter Zeilenlänge umbrechen“ + Länge 40 → Umbruch bei Spalte 40.
- [ ] **K8** Hilfslinie: Standard 80; Spalte 0 oder Menü Darstellung → „Hilfslinie anzeigen“ aus → Linie weg.
- [ ] **K9** Unsichtbare Zeichen an → Leerzeichen/Tabs/Zeilenenden sichtbar.
- [ ] **K10** Zeilennummern aus → Randspalte weg, Statusleiste rückt mit.
- [ ] **K11** Klammer-Hervorhebung/-Automatik/Anführungszeichen aus → E8–E13 verhalten sich entsprechend nicht mehr.
- [ ] **K12** Rechtschreibprüfung an → rote Wellenlinie unter Tippfehlern.
- [ ] **K13** „Leerzeichen am Zeilenende entfernen“ aus, `trailing.txt` sichern → Leerzeichen bleiben.
- [ ] **K14** Ignorierte Namen: `aaa.txt` anhängen → verschwindet aus dem Baum (und ⌘P, Suche). Danach entfernen.
- [ ] **K15** „Ordner vor Dateien“ aus → Baum wird gemischt sortiert.
- [ ] **K16** Standard-Kodierung „Western (Mac Roman)“, neue Datei mit „é“ sichern, Statusleiste zeigt Mac Roman.
- [ ] **K17** Positionsanzeige `Zeile %L, Spalte %C` → Statusleiste zeigt den Text.
- [ ] **K18** „Auf Standardwerte zurücksetzen“ → alles wieder wie am Anfang.

## L. Farbschemata

- [ ] **L1** Farbschema One Dark → dunkler Editor, App wird dunkel (auch bei hellem System). One Light → hell. Solarized Dark.
- [ ] **L2** Zurück auf „Nucleon (System)“ → folgt dem System (System-Darstellung umschalten testen).
- [ ] **L3** `cp ~/NucleonTest/eigenes-theme.json ~/.nucleon/themes/` (Ordner: Bearbeiten → Theme-Ordner im Finder zeigen), Einstellungen schließen und öffnen. *Erwartet:* „Testschema Orange“ ist wählbar und färbt entsprechend.

## M. Sprache und Hilfe

- [ ] **M1** Einstellungen → Allgemein → Sprache „English“. *Erwartet:* Menüs, Einstellungen, Statusleiste, Dialoge englisch; Systemmenüs (Edit, Window) erst nach Neustart.
- [ ] **M2** Neustart. *Erwartet:* auch Systemmenüs englisch.
- [ ] **M3** „System“ bei deutschem System → Deutsch; „Deutsch“ erzwingt Deutsch.
- [ ] **M4** Hilfe → „Nucleon Hilfe“ (⌘?). *Erwartet:* Fenster mit zehn Themen; Klick wechselt den Text; Sprache folgt der App; Links öffnen im Browser.
- [ ] **M5** Inspektor (⌥⌘I): Dateiinfos stimmen; „Offene Dokumente“ listet alle, Klick wechselt, Punkt bei ungesichert.

## N. Robustheit

- [ ] **N1** `big.txt` (3 MB) öffnen, am Anfang und Ende tippen, scrollen. *Erwartet:* flüssig genug, kein Hängen länger als eine Sekunde.
- [ ] **N2** `big.js`: Faltung/„Alle falten“. *Erwartet:* funktioniert nicht oder langsam, aber kein Absturz.
- [ ] **N3** Datei außerhalb ändern (in einem anderen Editor), zurück zu Nucleon wechseln. *Erwartet:* kein Absturz; Dateibaum aktualisiert sich.
- [ ] **N4** Datei löschen, während sie in Nucleon offen ist; ⌘S. *Erwartet:* kein Absturz, Datei wird neu geschrieben oder Fehlermeldung.
- [ ] **N5** 10 Minuten normal arbeiten (tippen, falten, teilen, suchen). *Erwartet:* kein Absturz, Speicher bleibt unauffällig.

## O. Sandbox und Trinkgeld (nur Schema „Nucleon-AppStore“)

- [ ] **O1** App starten, ⇧⌘O, einen Ordner wählen, Dateien öffnen, bearbeiten, sichern. *Erwartet:* alles geht; beim Sichern kein Fehler.
- [ ] **O2** App beenden und neu starten. *Erwartet:* Projekt und offene Tabs sind wieder da (gemerkter Zugriff). Datei → Projekt erneut öffnen funktioniert.
- [ ] **O3** Eine Datei außerhalb des Projekts per ⌘O öffnen, App neu starten. *Erwartet:* die Datei kommt zurück.
- [ ] **O4** *Erwartet:* keine Git-Markierungen in der Randspalte; Bearbeiten → Auf GitHub öffnen funktioniert in einem Projekt mit `origin`.
- [ ] **O5** Markdown-Vorschau (⌃⇧M). *Erwartet:* Text erscheint (nicht leer).
- [ ] **O6** Datei im Finder löschen, in Nucleon ⌘S. *Erwartet:* Datei wird neu angelegt oder Fehlermeldung, kein Absturz.
- [ ] **O7** Hilfe → Nucleon unterstützen. Mit StoreKit-Konfiguration: drei Stufen mit Preisen; Kauf (Testkauf) zeigt „Danke!“. Ohne Konfiguration: Hinweis „nur in der App-Store-Version“.
- [ ] **O7a** Herz-Symbol in der Fensterleiste und Link „Nucleon unterstützen“ auf dem leeren Startbildschirm: nur in der Store-Fassung mit StoreKit-Konfiguration sichtbar, öffnen das Trinkgeld-Fenster. In der DMG-Version (Schema „Nucleon“) fehlen beide.
- [ ] **O8** DMG-Version (Schema „Nucleon“): alles wie bisher, Git-Markierungen da, Einstellungen von Version 1.0.0 sind übernommen.

---

### Ergebnis melden

Kopiere diese Vorlage und fülle nur die Abweichungen aus:

```
Version/Commit: (git log -1 --oneline)
macOS:
Fehlgeschlagen:
  Nummer – was ich stattdessen sehe
Abstürze (Xcode-Konsole):
```
