#!/bin/bash
# Erzeugt Testdateien für docs/TESTPLAN.md in ~/NucleonTest (oder dem ersten Argument).
# Bestehende Testdaten werden neu angelegt; sonst fasst das Skript nichts an.
set -euo pipefail

DIR="${1:-$HOME/NucleonTest}"
rm -rf "$DIR"
mkdir -p "$DIR/project/src" "$DIR/project/node_modules" "$DIR/code"
cd "$DIR"

# --- Sprachen (Syntaxfärbung, Faltung, Snippets) ---------------------------------
cat > code/sample.swift <<'X'
import Foundation

struct Person: Codable {
    let name: String
    var age: Int = 42

    func greet(_ other: String) -> String {
        if age > 18 {
            return "Hallo \(other), ich bin \(name)"
        }
        return "Hi"
    }
}

// Kommentar
let p = Person(name: "Ada")
print(p.greet("Welt"))
X
cat > code/sample.js <<'X'
// Kommentar
const answer = 42;
function add(a, b) {
  if (a > b) {
    return a + b;
  }
  return `Summe: ${a + b}`;
}
class Greeter {
  constructor(name) { this.name = name; }
  hello() { console.log("Hallo " + this.name, true, null); }
}
X
cat > code/sample.py <<'X'
# Kommentar
import os

class Tier:
    def __init__(self, name):
        self.name = name

    def laut(self):
        if self.name == "Hund":
            return "Wau"
        return None

print(Tier("Hund").laut(), 3.14, True)
X
cat > code/sample.json <<'X'
{
  "name": "nucleon",
  "version": 1,
  "tags": ["editor", "mac"],
  "nested": { "ok": true, "none": null }
}
X
cat > code/sample.cfg <<'X'
# Kommentar
; auch ein Kommentar
[general]
name = Nucleon
debug = true
port: 8080

[paths]
home = /Users/test
X
cat > code/sample.md <<'X'
# Überschrift

Ein Absatz mit **fett**, *kursiv*, `code` und einem [Link](https://example.com).

- Punkt eins
- Punkt zwei

> Zitat

```
codeblock
```
X
cat > code/sample.html <<'X'
<!doctype html>
<html>
  <body>
    <h1 class="title">Hallo</h1>
    <!-- Kommentar -->
  </body>
</html>
X
cat > code/sample.sh <<'X'
#!/bin/bash
# Kommentar
for f in *.txt; do
  if [ -f "$f" ]; then
    echo "Datei: $f"
  fi
done
X
cat > code/sample.go <<'X'
package main

import "fmt"

func main() {
	x := 42
	fmt.Println("Hallo", x)
}
X
cat > code/sample.rs <<'X'
fn main() {
    let x: i32 = 42;
    println!("Hallo {}", x);
}
X
cat > code/sample.yml <<'X'
name: nucleon
tags:
  - editor
  - mac
enabled: true
X
cat > code/sample.toml <<'X'
[package]
name = "nucleon"
version = "0.1.0"
enabled = true
X
cat > code/sample.css <<'X'
/* Kommentar */
body {
  color: #333;
  margin: 0 auto;
}
X
cat > code/sample.c <<'X'
#include <stdio.h>

int main(void) {
    printf("Hallo\n");
    return 0;
}
X
cp code/sample.c code/sample.unknown     # unbekannte Endung → Klartext, Sprache von Hand wählen

# --- Kodierung, Zeilenenden, Leerzeichen --------------------------------------------
printf 'Umlaute: \xe4\xf6\xfc\xdf (Latin-1)\n' > code/latin1.txt
printf 'Umlaute: äöüß (UTF-16)\n' | iconv -f UTF-8 -t UTF-16 > code/utf16.txt
printf 'Zeile 1\r\nZeile 2\r\nZeile 3\r\n' > code/crlf.txt
printf 'Leerzeichen am Ende   \nTab am Ende\t\nnur Leerzeichen\n   \nkeine Zeile am Ende' > code/trailing.txt
printf '# Markdown\n\nharter Umbruch  \nnoch eine Zeile   \nEnde' > code/trailing.md
printf '\tTab eingerückt\n\t\tzwei Tabs\nohne\n' > code/tabs.txt
printf '  zwei Leerzeichen\n    vier Leerzeichen\nohne\n' > code/spaces.txt

# --- Textfunktionen ----------------------------------------------------------------
printf 'Zitrone\nbanane\nApfel\n10 Eintrag\n2 Eintrag\nbanane\n\nKirsche\n\n' > code/unsorted.txt
printf 'Das ist ein sehr langer Absatz, der bei der bevorzugten Zeilenlänge von achtzig Zeichen umgebrochen werden soll, damit man sieht, dass das Umbrechen funktioniert.\n\nZweiter Absatz, ebenfalls etwas länger als eine normale Zeile, damit auch hier ein Umbruch entsteht.\n' > code/long.txt
printf 'Er sagte "Hallo" und \x27tschüss\x27. Das ist\x27s.\n' > code/quotes.txt

# --- Vergleich --------------------------------------------------------------------
printf 'eins\nzwei\ndrei\nvier\nfünf\n' > code/diff-a.txt
printf 'eins\nzwei geändert\ndrei\nneu\nfünf\nsechs\n' > code/diff-b.txt

# --- Große Dateien ----------------------------------------------------------------
python3 - <<'PY'
import random
random.seed(1)
with open("code/big.txt", "w") as f:
    for i in range(60000):
        f.write(f"Zeile {i}: " + "x" * random.randint(10, 60) + "\n")
PY
dd if=/dev/zero of=code/zu-gross.bin bs=1 count=0 seek=201000000 2>/dev/null   # sparse, über 200 MB → wird nicht geöffnet
python3 -c "print('const x = 1; // zeile\\n' * 120000, end='')" > code/big.js     # ~2,5 MB: zu groß für Tree-sitter

# --- Projekt mit Git, ignorierten Namen und Punktdateien ------------------------------
cd project
cat > src/main.swift <<'X'
let a = 1
let b = 2
print(a + b)
X
echo "geheim" > .hidden-file
echo "x" > .DS_Store
echo "module.exports = 1" > node_modules/ignored.js
echo "ordner-vor-datei" > aaa.txt
mkdir -p zzz-ordner && echo "x" > zzz-ordner/inner.txt
git init -q .
git add -A
git -c user.name=Test -c user.email=test@example.invalid commit -q -m "Start"
# Nach dem Commit ändern, damit Git-Markierungen sichtbar sind:
cat > src/main.swift <<'X'
let a = 1
let b = 3
let c = 4
print(a + b + c)
X
cd ..

# --- Eigenes Farbschema zum Kopieren nach ~/.nucleon/themes -----------------------------
cat > eigenes-theme.json <<'X'
{
  "name": "Testschema Orange",
  "dark": true,
  "background": "#1E1A14",
  "foreground": "#F2E8D5",
  "keyword": "#FF9F43",
  "type": "#FECA57",
  "string": "#1DD1A1",
  "number": "#54A0FF",
  "comment": "#8395A7",
  "function": "#FF6B81",
  "constant": "#A29BFE",
  "property": "#48DBFB"
}
X

echo "Testdaten liegen in: $DIR"
find "$DIR" -maxdepth 2 -not -path '*/.git/*' | sort | head -60
