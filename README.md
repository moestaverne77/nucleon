# Nucleon

Ein nativer macOS-Texteditor im Geist von Atom (Projektordner, Dateibaum, Tabs, Fuzzy-Finder, Befehlspalette),
gebaut mit SwiftUI/AppKit nach den Regeln aus `macos-golden-gate-design`.

> Status: Gerüst. Der Code wurde auf Linux geschrieben und **noch nicht kompiliert**.
> Bitte auf dem Mac bauen und Fehlermeldungen zurückgeben.

## Starten

```bash
cd nucleon
swift run
```

Für eine echte App mit Bundle: in Xcode „macOS App (SwiftUI)“ anlegen und die Dateien aus `Sources/Nucleon` hineinziehen.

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
| ⌘/ | Kommentar umschalten |
| ⌘] / ⌘[ | Einrücken / Ausrücken |
| ⌃⌘↑ / ⌃⌘↓ | Zeile verschieben |
| ⇧⌘D / ⌃⇧K / ⌘J | Zeilen duplizieren / löschen / verbinden |
| ⌘L / ⌃G | Zeile auswählen / Gehe zu Zeile |
| ⌘F / ⌥⌘F / ⌘G | Suchen / Ersetzen / Nächster Treffer |
| ⌘+ / ⌘- / ⌘0 | Schriftgröße |
| ⌥⌘I | Inspektor ein-/ausblenden |

## Menüstruktur

Nach Atoms `menus/darwin.cson`: Nucleon, Datei, Bearbeiten, Darstellung, Auswahl, Suchen, Fenster, Hilfe.
Undo/Redo, Zwischenablage, Vollbild, Seitenleiste, Fenster-Menü und Dienste liefert das System.
Nicht übernommen, weil es dafür noch keine Funktion gibt: Panes teilen, Packages, Folding, Mehrfachauswahl,
Developer-Menü, Neues Fenster, Konfigurations-Dateien (Config, Init Script, Keymap, Snippets, Stylesheet).

## Beliebige Dateien öffnen

- **In der App:** Jede Datei öffnet sich, auch Binärdateien und unbekannte Endungen. Die Kodierung wird erkannt (UTF-8, UTF-16 mit BOM, sonst Latin-1 als verlustfreier Byte-Fallback). Gespeichert wird in derselben Kodierung, die Datei wird also nicht verfälscht. Über 200 MB wird nicht geöffnet.
- **Drag & Drop** auf das Fenster oder das Dock-Icon, `open -a Nucleon <datei>` und ⌘O.
- **Finder „Öffnen mit“** funktioniert nur in einer gebauten App mit Bundle, nicht bei `swift run`. Trage in Xcode beim Target unter *Info → Document Types* die Typen aus `Resources/Info-Document-Types.plist` ein (`public.data`, `public.item`, `public.text`, `public.folder`, Rolle *Editor*, Rang *Alternate*). Danach erscheint Nucleon im Finder bei jeder Datei.
- Das Setzen als Standard-App für eine Endung machst du im Finder: Datei wählen → ⌘I → *Öffnen mit* → *Alle ändern …*.

## App-Icon

`Sources/Nucleon/AppIcon.swift` zeichnet das Icon zur Laufzeit (Dock bei `swift run`).
Für Xcode: `python3 scripts/make_icon.py` erzeugt `Assets/AppIcon.png` (1024 px). Das ziehst du in den Asset-Katalog unter *AppIcon*.

## Design-Audit (Format der Regeln)

1. **Pane-Map:** ganzhohe Quellenliste | durchgehende Editorfläche | optionaler Inspektor.
2. **Container:** Kartenbudget null. Kein Rahmen um Fenster, Seitenleiste, Editor oder Inspektor. Tabs sind eine flache Leiste mit Haarlinie; nur der aktive Tab hat einen Zustandshintergrund.
3. **Glas:** Nur System-Chrome (Toolbar, Seitenleiste, Sheet der Palette). Kein eigenes `glassEffect`, Editor und Dateibaum bleiben ruhig.
4. **Komponenten:** `NavigationSplitView`, `List(.sidebar)`, `.inspector`, `.toolbar`, `Form(.grouped)`, `ContentUnavailableView`, `Settings`-Scene, Menübefehle.
5. **Zustände:** Mindestgröße 720×440, Seitenleiste/Inspektor einklappbar, Leerzustände vorhanden.
6. **Barrierefreiheit:** Symbol-Buttons mit Label/Help, semantische Farben, Tastaturbedienung, kein Verlass auf Transparenz.
7. **Quellen:** `SKILL.md` und `references/` aus github/awesome-copilot. Das Figma-Kit und die macOS-27-SDK-Symbole wurden nicht geprüft.

## Offen

- Syntax-Highlighting ist regelbasiert (Regex, siehe `SyntaxHighlighter.swift`) und deckt Swift, JS/TS, Python, Ruby, Go, Rust, C-Familie, Shell, YAML/TOML, JSON und CSS ab. Tree-sitter wäre die genauere Ausbaustufe.
- Zeilennummern, Split-Panes
- Mehrere Fenster (Workspace ist aktuell ein gemeinsamer Zustand)
- Dateibaum-Live-Updates (FSEvents), Suche im Projekt, Git-Status
- Pakete/Themes aus Atom laufen nicht; ein neues Erweiterungsmodell wäre eine eigene Entscheidung
- Prüfen in Hell/Dunkel, inaktivem Fenster, Reduce Transparency, VoiceOver
