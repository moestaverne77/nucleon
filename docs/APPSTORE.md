# Mac App Store

Nucleon gibt es in zwei Fassungen aus demselben Code:

| | DMG (Direktvertrieb) | Mac App Store |
| --- | --- | --- |
| Konfiguration | `Release` | `AppStore` |
| App-Sandbox | nein | ja (`Config/Nucleon-AppStore.entitlements`) |
| Git-Markierungen in der Randspalte | ja | **nein** (die Sandbox verbietet das Starten von `git`) |
| „Auf GitHub öffnen“ | ja | ja (liest `.git/config` und `.git/HEAD` selbst) |
| Trinkgeld (Hilfe → Nucleon unterstützen) | Hinweis „nur in der App-Store-Version“ | ja (StoreKit) |
| Projekte nach dem Neustart | direkt | über gemerkte Zugriffe („Security-scoped Bookmarks“, `Bookmarks.swift`) |

Die Bundle-ID ist `de.moestaverne.Nucleon`. Version 1.0.0 trug noch `io.github.moestaverne77.nucleon`;
beim ersten Start der neuen DMG-Version werden die Einstellungen von dort übernommen (`LegacyMigration`).

## Lokal bauen und ausprobieren

```bash
scripts/make_xcodeproj.sh
```

In Xcode das Schema **Nucleon-AppStore** wählen (läuft in der Konfiguration `AppStore`, also mit Sandbox). Dass die Sandbox wirklich aktiv ist, zeigt der Pfad `~/Library/Containers/de.moestaverne.Nucleon`: er entsteht erst beim ersten Start mit Sandbox.
Für das Trinkgeld im Schema unter *Edit Scheme → Run → Options → StoreKit Configuration* die Datei `Nucleon.storekit` wählen
(das Schema `Nucleon-AppStore` bringt sie schon mit, das normale Schema nicht).

Archivieren für den Store: Schema `Nucleon-AppStore` → *Product → Archive* (nutzt die Konfiguration `AppStore`) → *Distribute App → App Store Connect*.

## App Store Connect

1. Neue App mit Bundle-ID `de.moestaverne.Nucleon` anlegen (Plattform macOS).
2. Drei Käufe als **Verbrauchsartikel** anlegen, Produkt-IDs genau so:
   - `de.moestaverne.Nucleon.tip.small` (Kleiner Kaffee, 1,99 €)
   - `de.moestaverne.Nucleon.tip.medium` (Großer Kaffee, 4,99 €)
   - `de.moestaverne.Nucleon.tip.large` (Kaffee und Kuchen, 9,99 €)
3. Den Store-Eintrag ausfüllen, siehe unten „Store-Eintrag (Vorschlag)“.
4. Exportvorschriften: `ITSAppUsesNonExemptEncryption` steht auf `false`.
5. In Name, Untertitel und Stichwörtern weder „Atom“ noch „BBEdit“ verwenden.
6. Die Käufe müssen mit der ersten Version zur Prüfung eingereicht werden.

## Bekannte Grenzen der Sandbox-Fassung

- Keine Git-Markierungen. Ein Ersatz ohne `git` (zum Beispiel libgit2) wäre ein eigenes Vorhaben.
- Eigene Themes und Snippets liegen im Container der App (`~/Library/Containers/de.moestaverne.Nucleon/Data/.nucleon/`), nicht in deinem Home-Ordner.
- Ein Projekt aus „Zuletzt geöffnet“, für das kein Zugriff gemerkt ist, muss einmal neu gewählt werden.
- `Privacy`-Manifest (`Config/PrivacyInfo.xcprivacy`): die angegebenen Gründe für `UserDefaults` und Dateizeitstempel sind nicht gegen Apples Liste geprüft.

## Store-Eintrag (Vorschlag, nach dem Muster von Regal)

| Feld | Vorschlag |
| --- | --- |
| Name im Store | **Nucleon Editor** („Nucleon“ allein war vergeben). Auf dem Mac heißt die App weiter „Nucleon“. |
| Untertitel (max. 30) | Code, Markdown und Notizen |
| Kategorie | Entwicklerwerkzeuge |
| Schlüsselwörter (max. 100) | `Texteditor,Quelltext,Entwickler,Syntax,Programmieren,Snippets,Git,Text,Skript,Projekt,Faltung` (ohne Wörter aus Name und Untertitel, die Apple ohnehin auswertet) |
| Support-URL | `https://github.com/moestaverne77/nucleon` |
| Marketing-URL | `https://github.com/moestaverne77/nucleon` |
| Datenschutz-URL | `https://github.com/moestaverne77/nucleon/blob/main/PRIVACY.md` |
| Copyright | `2026 Moritz Hertel` |
| Version | 1.0 |
| Altersfreigabe | 4+ (keine bedenklichen Inhalte, kein freier Webzugang) |
| App-Datenschutz | „Daten werden nicht erhoben“ |
| Preis | kostenlos, mit drei Trinkgeld-Käufen |

**Wichtig:** Support-, Marketing- und Datenschutz-URL müssen für Apple und alle Nutzer **öffentlich erreichbar** sein.
Das Repository muss dafür öffentlich sein (oder die Seiten liegen woanders). Solange es privat ist, laufen die Links ins Leere.

**Beschreibung (Deutsch):**
Nucleon ist ein schneller, nativer Texteditor für den Mac. Öffne einzelne Dateien oder ganze Ordner als Projekt, arbeite mit Tabs
und geteilten Bereichen, falte Code, suche im ganzen Projekt und färbe Quelltext in vielen Sprachen ein. Dazu gibt es
Mehrfachauswahl, Snippets, Markdown-Vorschau, Farbschemata, Zeilen- und Textwerkzeuge und einen Vergleich von Dateien.
Nucleon ist kostenlos, der Quellcode ist einsehbar (MIT-Lizenz mit Commons Clause). Es sammelt keine Daten. Wenn es dir gefällt, kannst du die Entwicklung mit einem Trinkgeld unterstützen; dafür wird nichts freigeschaltet.

**Description (English):**
Nucleon is a fast, native text editor for the Mac. Open single files or whole folders as a project, work with tabs and split panes,
fold code, search the whole project and get syntax colouring for many languages. It also offers multiple cursors, snippets, a Markdown preview,
colour schemes, line and text tools and a file comparison. Nucleon is free, its source code is available to view (MIT with Commons Clause), and it collects no data.
If you like it, you can support its development with an optional tip; nothing is unlocked by it.

**Hinweise für das App-Review:** Die App öffnet beliebige Dateien über Öffnen-Dialog, Drag-and-drop und „Öffnen mit“ (Sandbox mit
vom Nutzer gewählten Dateien und Bookmarks). Die Netzwerkberechtigung ist für die Markdown-Vorschau (WebKit) und das Trinkgeld (StoreKit) gesetzt.
Die Käufe sind reines Trinkgeld und schalten keine Funktion frei.
