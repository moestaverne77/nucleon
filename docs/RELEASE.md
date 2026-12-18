# Nucleon veröffentlichen

Der Workflow `.github/workflows/release.yml` baut Nucleon auf GitHub (macOS-Runner) als **universelle App**
(Apple Silicon und Intel), signiert sie und legt **DMG** und **ZIP** samt Prüfsummen bereit.

## Bauen lassen

**Variante 1 – Tag pushen (erzeugt ein GitHub Release):**

```bash
git tag v0.1.0
git push origin v0.1.0
```

**Variante 2 – von Hand:** GitHub → Actions → „App bauen und veröffentlichen“ → *Run workflow*,
Version eintragen. Ohne Haken bei „Als GitHub Release veröffentlichen“ liegt das Ergebnis nur als Artefakt
(30 Tage) im Lauf, mit Haken wird zusätzlich ein Release angelegt.

Ein Lauf dauert etwa 10 bis 20 Minuten. Das Ergebnis findest du unter *Releases* (Dateien `Nucleon-<Version>.dmg`
und `.zip`) bzw. am Ende des Laufs unter *Artifacts*. Im privaten Repository sehen nur Berechtigte die Downloads;
melde dich dafür auf github.com an.

> Kosten: Bei privaten Repositories zählen macOS-Minuten zehnfach gegen das kostenlose Kontingent
> (2000 Minuten im Monat, also etwa 200 macOS-Minuten). Ein Lauf braucht grob 15 Minuten.

## Ohne Apple-Entwicklerkonto (Vorgabe)

Ohne hinterlegte Zugangsdaten wird die App **ad hoc signiert**. Sie läuft auf jedem Mac, aber macOS blockiert den
ersten Start einer heruntergeladenen, nicht notarisierten App. Einmalig:

1. DMG öffnen, **Nucleon** in „Programme“ ziehen.
2. Ersten Start versuchen (macOS meldet „nicht überprüft“ oder „beschädigt“), dann **Systemeinstellungen →
   Datenschutz & Sicherheit → Trotzdem öffnen**. Oder im Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/Nucleon.app
```

Danach startet sie normal. Für Tests auf deinem eigenen Mac reicht das.

## Mit Apple-Entwicklerkonto (signiert und notarisiert)

Dann startet die App ohne jede Warnung. Voraussetzung ist das Apple Developer Program (99 US-Dollar im Jahr).

1. **Zertifikat „Developer ID Application“ erstellen:** developer.apple.com → Certificates → „+“ → Developer ID Application.
   (Oder in Xcode → Settings → Accounts → Manage Certificates → „+“ → Developer ID Application.)
2. **Als .p12 exportieren:** Schlüsselbundverwaltung → Zertifikat samt privatem Schlüssel wählen → Exportieren → `.p12`, mit Passwort.
3. **App-spezifisches Passwort** für die Notarisierung erzeugen: account.apple.com → Anmeldung und Sicherheit → App-spezifische Passwörter.
4. **Team-ID** nachsehen: developer.apple.com → Membership.
5. **Als Secrets im Repository hinterlegen** (Settings → Secrets and variables → Actions, oder mit `gh`):

```bash
base64 -i Zertifikat.p12 | gh secret set MACOS_CERTIFICATE --repo moestaverne77/nucleon
gh secret set MACOS_CERTIFICATE_PASSWORD --repo moestaverne77/nucleon
gh secret set NOTARY_APPLE_ID --repo moestaverne77/nucleon
gh secret set NOTARY_PASSWORD --repo moestaverne77/nucleon
gh secret set NOTARY_TEAM_ID --repo moestaverne77/nucleon
```

| Secret | Inhalt |
| --- | --- |
| `MACOS_CERTIFICATE` | die .p12-Datei, base64-kodiert |
| `MACOS_CERTIFICATE_PASSWORD` | Passwort der .p12 |
| `NOTARY_APPLE_ID` | Apple-ID (E-Mail) des Entwicklerkontos |
| `NOTARY_PASSWORD` | das app-spezifische Passwort |
| `NOTARY_TEAM_ID` | zehnstellige Team-ID |

Ab dem nächsten Lauf wird mit Developer ID signiert, bei Notar-Zugangsdaten auch notarisiert und gestapelt.
Die Release-Beschreibung nennt, was zutraf.

Die Secrets gehören nur in die Repository-Einstellungen, nie in den Code und nie in `project.yml`.

## Was der Workflow tut

1. Version aus dem Tag (`v0.1.0` → `0.1.0`) oder der Eingabe.
2. `xcodegen generate`, dann `xcodebuild` für `arm64` und `x86_64` (Release).
3. Signieren (Developer ID mit Hardened Runtime, sonst ad hoc), bei Zugangsdaten notarisieren.
4. `Nucleon-<Version>.zip`, `Nucleon-<Version>.dmg` und `SHA256SUMS.txt`.
5. Artefakt hochladen und, bei Tag oder Haken, ein Release (als Vorabversion) anlegen.

Schlägt der Bau fehl, findest du die Meldung im Lauf unter Actions → Schritt „App bauen“. Schick sie mir, dann korrigiere ich sie.
