## Nucleon 1.0

Der erste Release von Nucleon: ein nativer macOS-Texteditor, der Atom fortführt (SwiftUI und AppKit, macOS 14 oder neuer, Apple Silicon und Intel, Deutsch und Englisch).

### Was drin ist

- **Projekte und Dateien:** Ordner als Projekt, Dateibaum mit Umbenennen im Baum (Return), Fuzzy-Dateisuche (⌘P), Befehlspalette (⇧⌘P), Projektsuche mit Ersetzen (⇧⌘F), mehrere Fenster, jedes mit eigenem Projekt.
- **Editor:** Tabs mit Ziehen und Scrollen, beliebig verschachtelte Bereiche, Faltung, Mehrfachauswahl, Klammerabgleich und -automatik, Snippets, Wortvorschläge beim Tippen, Markdown-Vorschau, Symbolliste (⌘R), Git-Markierungen in der Randspalte.
- **Syntaxfärbung** mit Tree-sitter für 14 Sprachen, sonst Regex-Färbung. Farbschemata: System, One Dark, One Light, Solarized Dark und eigene als JSON.
- **Textwerkzeuge:** Zeilen sortieren, Duplikate entfernen, umbrechen, Anführungszeichen, Tabs und Leerzeichen, Vergleich mit Datei oder gesicherter Fassung.
- **Dateien:** jede Datei lässt sich öffnen, Kodierung wird erkannt und beim Sichern beibehalten, Zeilenenden umschaltbar, Wiederherstellung nach einem Absturz, Änderungen außerhalb von Nucleon werden erkannt.
- **Große Dateien** (mehrere MB) öffnen zügig, mit einer Anzeige während des Ladens.
- **Einstellungen** nach dem Vorbild von Atom: Schrift, Zeilenhöhe, Tabs, Umbruch, Hilfslinie, unsichtbare Zeichen und mehr. Eingebaute Hilfe (Menü Hilfe).

### Bekannte Einschränkungen

- Faltung ist bei Dateien über etwa 400.000 Zeichen abgeschaltet.
- Tastenkürzel mit ⇧ und Pfeiltaste kommen auf manchen Tastaturen nicht an; die Befehle stehen auch in den Menüs.
- Systemmenüs (Bearbeiten, Fenster, Hilfe) wechseln die Sprache erst nach einem Neustart.
- Tree-sitter fehlt noch für C#, C++, Ruby, PHP und Markdown; dort färbt die Regex-Färbung.
- Die Markdown-Vorschau ist einfach gehalten (keine Tabellen, keine Bilder).
- Atom-Pakete und -Themes laufen nicht.

### Installation

DMG öffnen, **Nucleon** in „Programme“ ziehen, starten. Die App ist signiert und notarisiert.

Fehler bitte als [Issue](https://github.com/moestaverne77/nucleon/issues/new) melden.
