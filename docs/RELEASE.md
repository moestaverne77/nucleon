# Nucleon veröffentlichen

Zwei Wege, wie bei Regal: **lokal auf deinem Mac** (Standard) oder **automatisch auf GitHub**.

## Weg 1: lokal mit `scripts/release.sh` (signiert und notarisiert)

Dasselbe Verfahren wie bei Regal (Team-ID `64L64HAPWZ` steht in `project.yml`).

**Einmalig pro Mac** (hast du für Regal schon gemacht):

1. Zertifikat „Developer ID Application“: Xcode → Settings → Accounts → Team → Manage Certificates → „+“.
2. Notar-Profil im Schlüsselbund. Das Profil `regal-notary` gehört zum Konto und gilt auch für Nucleon:

```bash
xcrun notarytool store-credentials regal-notary --apple-id DEINE@APPLE-ID --team-id 64L64HAPWZ
```

3. Werkzeuge: `brew install gh xcodegen`, dann `gh auth login`.

**Bei jedem Release:** erst alles committen und pushen, dann

```bash
scripts/release.sh 0.2.0 "Kurzbeschreibung"
```

**Probelauf zuerst:** `scripts/release.sh --dry-run 0.2.0` macht alles bis zum fertigen ZIP/DMG in `dist/`
(inklusive Notarisierung), ändert aber nichts im Repository und veröffentlicht nichts. Das Release danach ohne `--dry-run`.

Das Skript prüft Werkzeuge, saubere Working Copy und dass die Version frei ist, erhöht die Build-Nummer, setzt
`MARKETING_VERSION`, baut universell (arm64 + x86_64), signiert mit Developer ID (Hardened Runtime, Zeitstempel),
notarisiert und heftet das Ticket an, prüft Gatekeeper, erstellt `Nucleon-<Version>.zip` und `.dmg` samt Prüfsummen,
committet die Versionsänderung, pusht Tag und legt das GitHub-Release an. Anderes Notar-Profil:
`NOTARY_PROFILE=mein-profil scripts/release.sh …`.

Der Mac-App-Store-Weg ist für Nucleon noch nicht eingerichtet (keine zweite Variante, kein Store-Schema).

## Weg 2: automatisch auf GitHub (Actions)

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

## Actions ohne hinterlegte Zugangsdaten (Vorgabe)

Ohne hinterlegte Zugangsdaten wird die App **ad hoc signiert**. Sie läuft auf jedem Mac, aber macOS blockiert den
ersten Start einer heruntergeladenen, nicht notarisierten App. Einmalig:

1. DMG öffnen, **Nucleon** in „Programme“ ziehen.
2. Ersten Start versuchen (macOS meldet „nicht überprüft“ oder „beschädigt“), dann **Systemeinstellungen →
   Datenschutz & Sicherheit → Trotzdem öffnen**. Oder im Terminal:

```bash
xattr -dr com.apple.quarantine /Applications/Nucleon.app
```

Danach startet sie normal. Für Tests auf deinem eigenen Mac reicht das.

## Actions mit Zugangsdaten (signiert und notarisiert)

Dann startet die App ohne jede Warnung. Du hast das Entwicklerkonto schon; für Actions müssen Zertifikat und Passwort zusätzlich als Secrets ins Repository, weil der Runner deinen Schlüsselbund nicht kennt.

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
