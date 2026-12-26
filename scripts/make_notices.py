#!/usr/bin/env python3
"""Erzeugt THIRD-PARTY-NOTICES.md und Sources/Nucleon/Licenses.swift aus den Lizenzdateien.

Lizenztexte liegen in docs/licenses/ (Atom, Themes, Swift-Pakete) und Grammars/LICENSES/ (Tree-sitter-Grammatiken).
Aufruf (im Repository): python3 scripts/make_notices.py
"""
import pathlib

root = pathlib.Path(__file__).resolve().parent.parent
docs = root / "docs" / "licenses"
gram = root / "Grammars" / "LICENSES"

# (Name, wofür, Quelle, Datei)
atom = "https://github.com/atom/"
components = [
    ("Nucleon", "Diese App", "https://github.com/moestaverne77/nucleon", root / "LICENSE"),
    ("Atom", "Vorbild für Menüs, Einstellungen und Bedienung", atom + "atom", docs / "atom.LICENSE"),
    ("Atom language-javascript", "Snippets (JavaScript)", atom + "language-javascript", docs / "atom-language-javascript.LICENSE"),
    ("Atom language-python", "Snippets (Python)", atom + "language-python", docs / "atom-language-python.LICENSE"),
    ("Atom language-go", "Snippets (Go)", atom + "language-go", docs / "atom-language-go.LICENSE"),
    ("Atom language-ruby", "Snippets (Ruby)", atom + "language-ruby", docs / "atom-language-ruby.LICENSE"),
    ("Atom language-shellscript", "Snippets (Shell)", atom + "language-shellscript", docs / "atom-language-shellscript.LICENSE"),
    ("Atom language-css", "Snippets (CSS)", atom + "language-css", docs / "atom-language-css.LICENSE"),
    ("Atom language-c", "Snippets (C und C++)", atom + "language-c", docs / "atom-language-c.LICENSE"),
    ("Atom One Dark Syntax", "Farbschema „One Dark“", atom + "one-dark-syntax", docs / "atom-one-dark-syntax.LICENSE"),
    ("Atom One Light Syntax", "Farbschema „One Light“", atom + "one-light-syntax", docs / "atom-one-light-syntax.LICENSE"),
    ("Atom Solarized Dark Syntax", "Farbschema „Solarized Dark“", atom + "solarized-dark-syntax", docs / "atom-solarized-dark-syntax.LICENSE"),
    ("Solarized", "Farbpalette von Ethan Schoonover", "https://github.com/altercation/solarized", docs / "solarized.LICENSE"),
    ("Tree-sitter", "Syntaxbäume für die Einfärbung", "https://github.com/tree-sitter/tree-sitter", docs / "tree-sitter.LICENSE"),
    ("SwiftTreeSitter", "Swift-Anbindung an Tree-sitter", "https://github.com/tree-sitter/swift-tree-sitter", docs / "swift-tree-sitter.LICENSE"),
]
grammars = [
    ("bash", "tree-sitter/tree-sitter-bash"), ("c", "tree-sitter/tree-sitter-c"), ("css", "tree-sitter/tree-sitter-css"),
    ("go", "tree-sitter/tree-sitter-go"), ("html", "tree-sitter/tree-sitter-html"), ("java", "tree-sitter/tree-sitter-java"),
    ("javascript", "tree-sitter/tree-sitter-javascript"), ("json", "tree-sitter/tree-sitter-json"),
    ("python", "tree-sitter/tree-sitter-python"), ("rust", "tree-sitter/tree-sitter-rust"),
    ("swift", "alex-pinkus/tree-sitter-swift"), ("toml", "tree-sitter-grammars/tree-sitter-toml"),
    ("typescript", "tree-sitter/tree-sitter-typescript"), ("yaml", "tree-sitter-grammars/tree-sitter-yaml"),
]
for name, repo in grammars:
    components.append((f"tree-sitter-{name}", "Grammatik und Hervorhebungsregeln (" + name + ")",
                       "https://github.com/" + repo, gram / f"{name}.LICENSE"))

intro = """Nucleon steht unter der MIT-Lizenz mit Commons Clause (Text unten). Die Commons Clause gilt nur für den eigenen Code von Nucleon.
Es enthält oder verwendet außerdem die folgenden Werke Dritter. Ihre Lizenzen verlangen, dass der
Urheberrechtsvermerk und der Lizenztext mitgeliefert werden. Das geschieht hier.

Nucleon ist unabhängig von Atom, GitHub und BBEdit. Die Namen werden nur zur Beschreibung der Herkunft genannt.
"""

md = ["# Lizenzen und Danksagung\n", intro]
plain = [intro]
for name, use, url, path in components:
    text = path.read_text().strip()
    md.append(f"\n## {name}\n\n{use} · {url}\n\n```\n{text}\n```\n")
    plain.append(f"\n{'=' * 72}\n{name}\n{use}\n{url}\n{'-' * 72}\n{text}\n")
(root / "THIRD-PARTY-NOTICES.md").write_text("\n".join(md))

body = "\n".join(plain)
assert '"""#' not in body
swift = ('// Erzeugt von scripts/make_notices.py – nicht von Hand ändern.\n'
         'enum Licenses {\n    static let text = #"""\n' + body + '\n"""#\n}\n')
(root / "Sources" / "Nucleon" / "Licenses.swift").write_text(swift)
print(len(components), "Komponenten,", len(body) // 1024, "KB")
