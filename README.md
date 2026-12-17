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
| ⌘S / ⌘W | Speichern / Tab schließen |
| ⌥⌘I | Inspektor ein-/ausblenden |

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
