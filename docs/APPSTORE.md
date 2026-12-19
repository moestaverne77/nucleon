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

In Xcode das Schema **Nucleon-AppStore** wählen (baut mit Sandbox in der Konfiguration `Debug`).
Für das Trinkgeld im Schema unter *Edit Scheme → Run → Options → StoreKit Configuration* die Datei `Nucleon.storekit` wählen
(das Schema `Nucleon-AppStore` bringt sie schon mit, das normale Schema nicht).

Archivieren für den Store: Schema `Nucleon-AppStore` → *Product → Archive* (nutzt die Konfiguration `AppStore`) → *Distribute App → App Store Connect*.

## App Store Connect

1. Neue App mit Bundle-ID `de.moestaverne.Nucleon` anlegen (Plattform macOS).
2. Drei Käufe als **Verbrauchsartikel** anlegen, Produkt-IDs genau so:
   - `de.moestaverne.Nucleon.tip.small` (Kleiner Kaffee)
   - `de.moestaverne.Nucleon.tip.medium` (Ein Kaffee)
   - `de.moestaverne.Nucleon.tip.large` (Großer Kaffee)
3. Preise, Beschreibung, Screenshots, Kategorie, Altersfreigabe, Datenschutz-URL und App-Datenschutz (Nucleon sammelt nichts) eintragen.
4. Exportvorschriften: `ITSAppUsesNonExemptEncryption` steht auf `false`.
5. In Name, Untertitel und Stichwörtern weder „Atom“ noch „BBEdit“ verwenden.
6. Die Käufe müssen mit der ersten Version zur Prüfung eingereicht werden.

## Bekannte Grenzen der Sandbox-Fassung

- Keine Git-Markierungen. Ein Ersatz ohne `git` (zum Beispiel libgit2) wäre ein eigenes Vorhaben.
- Eigene Themes und Snippets liegen im Container der App (`~/Library/Containers/de.moestaverne.Nucleon/Data/.nucleon/`), nicht in deinem Home-Ordner.
- Ein Projekt aus „Zuletzt geöffnet“, für das kein Zugriff gemerkt ist, muss einmal neu gewählt werden.
- `Privacy`-Manifest (`Config/PrivacyInfo.xcprivacy`): die angegebenen Gründe für `UserDefaults` und Dateizeitstempel sind nicht gegen Apples Liste geprüft.
