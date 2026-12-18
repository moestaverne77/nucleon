#!/usr/bin/env python3
"""Übernimmt Tree-sitter-Grammatiken aus geklonten Originalrepos in das lokale Paket `Grammars/`
und erzeugt `Sources/Nucleon/GrammarQueries.swift` mit den Highlight-Abfragen.

Aufruf:  python3 scripts/vendor_grammars.py <Ordner mit den Klonen>
Erwartet Klone namens tree-sitter-<sprache> (Swift: Tag *-with-generated-files). Versionen siehe Grammars/VERSIONS.txt.
Alle Grammatiken stehen unter MIT-Lizenz; die Lizenzen liegen in Grammars/LICENSES/.
"""
import os, shutil, sys

root = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
src_dir = os.path.abspath(sys.argv[1])
out = os.path.join(root, "Grammars")
shutil.rmtree(out, ignore_errors=True)
os.makedirs(os.path.join(out, "Sources"))
os.makedirs(os.path.join(out, "LICENSES"))

# (Zielname, Klonordner, [Funktionen], zusätzliche Dateien in src/)
SIMPLE = [
    ("Swift", "swift", ["tree_sitter_swift"], []),
    ("JavaScript", "javascript", ["tree_sitter_javascript"], []),
    ("Python", "python", ["tree_sitter_python"], []),
    ("JSON", "json", ["tree_sitter_json"], []),
    ("CSS", "css", ["tree_sitter_css"], []),
    ("HTML", "html", ["tree_sitter_html"], ["tag.h"]),
    ("Bash", "bash", ["tree_sitter_bash"], []),
    ("Go", "go", ["tree_sitter_go"], []),
    ("Rust", "rust", ["tree_sitter_rust"], []),
    ("Java", "java", ["tree_sitter_java"], []),
    ("C", "c", ["tree_sitter_c"], []),
    ("YAML", "yaml", ["tree_sitter_yaml"], ["schema.core.c"]),
    ("TOML", "toml", ["tree_sitter_toml"], []),
]

def header(target, funcs):
    guard = "TREE_SITTER_%s_H_" % target.upper()
    decl = "\n".join("const TSLanguage *%s(void);" % f for f in funcs)
    return f"""#ifndef {guard}
#define {guard}

typedef struct TSLanguage TSLanguage;

#ifdef __cplusplus
extern "C" {{
#endif

{decl}

#ifdef __cplusplus
}}
#endif

#endif
"""

def copy_src(src, dst, extra):
    os.makedirs(dst)
    for name in ["parser.c", "scanner.c"] + extra:
        p = os.path.join(src, name)
        if os.path.exists(p):
            shutil.copy(p, dst)
    shutil.copytree(os.path.join(src, "tree_sitter"), os.path.join(dst, "tree_sitter"))

def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()

queries = {}
products = []
targets = []

for target, name, funcs, extra in SIMPLE:
    repo = os.path.join(src_dir, "tree-sitter-" + name)
    t = "TreeSitter" + target
    base = os.path.join(out, "Sources", t)
    copy_src(os.path.join(repo, "src"), os.path.join(base, "src"), extra)
    os.makedirs(os.path.join(base, "include"))
    open(os.path.join(base, "include", t + ".h"), "w").write(header(t, funcs))
    shutil.copy(os.path.join(repo, "LICENSE"), os.path.join(out, "LICENSES", name + ".LICENSE"))
    srcs = ["src/parser.c"] + (["src/scanner.c"] if os.path.exists(os.path.join(base, "src", "scanner.c")) else [])
    targets.append((t, srcs, ["src"]))
    qp = os.path.join(repo, "queries", "highlights.scm")
    queries[name] = read(qp) if os.path.exists(qp) else ""

# JavaScript: JSX-Abfrage dazu
jsx = read(os.path.join(src_dir, "tree-sitter-javascript", "queries", "highlights-jsx.scm"))
queries["jsx"] = queries["javascript"] + "\n" + jsx

# TypeScript + TSX: zwei Parser in einem Ziel, gemeinsamer Scanner-Header
ts_repo = os.path.join(src_dir, "tree-sitter-typescript")
t = "TreeSitterTypeScript"
base = os.path.join(out, "Sources", t)
for sub in ("typescript", "tsx"):
    copy_src(os.path.join(ts_repo, sub, "src"), os.path.join(base, sub, "src"), [])
os.makedirs(os.path.join(base, "common"))
shutil.copy(os.path.join(ts_repo, "common", "scanner.h"), os.path.join(base, "common"))
os.makedirs(os.path.join(base, "include"))
open(os.path.join(base, "include", t + ".h"), "w").write(header(t, ["tree_sitter_typescript", "tree_sitter_tsx"]))
shutil.copy(os.path.join(ts_repo, "LICENSE"), os.path.join(out, "LICENSES", "typescript.LICENSE"))
targets.append((t, ["typescript/src/parser.c", "typescript/src/scanner.c", "tsx/src/parser.c", "tsx/src/scanner.c"],
                ["typescript/src", "tsx/src"]))
ts_q = read(os.path.join(ts_repo, "queries", "highlights.scm"))
queries["typescript"] = queries["javascript"] + "\n" + ts_q
queries["tsx"] = queries["jsx"] + "\n" + ts_q

# Package.swift
lines = ['// swift-tools-version: 5.9', '// Erzeugt von scripts/vendor_grammars.py – nicht von Hand ändern.', 'import PackageDescription', '',
         'let package = Package(', '    name: "Grammars",', '    platforms: [.macOS(.v14)],',
         '    products: [.library(name: "TreeSitterGrammars", targets: [' + ", ".join('"%s"' % t for t, _, _ in targets) + '])],',
         '    targets: [']
for t, srcs, paths in targets:
    lines.append('        .target(')
    lines.append('            name: "%s",' % t)
    lines.append('            path: "Sources/%s",' % t)
    lines.append('            sources: [' + ", ".join('"%s"' % s for s in srcs) + '],')
    lines.append('            publicHeadersPath: "include",')
    # -w: Warnungen der fremden Parser-Quellen stummschalten (sie sind unverändert aus den Original-Repos).
    lines.append('            cSettings: [' + ", ".join('.headerSearchPath("%s")' % p for p in paths) + ', .unsafeFlags(["-w"])]')
    lines.append('        ),')
lines += ['    ],', '    cLanguageStandard: .c11', ')', '']
open(os.path.join(out, "Package.swift"), "w").write("\n".join(lines))

# Abfragen als Swift-Datei (kein Bundle nötig, funktioniert in Xcode und mit swift run)
sw = ["// Erzeugt von scripts/vendor_grammars.py aus den highlights.scm der Grammatik-Repos (alle MIT).",
      "// swiftlint:disable all", "enum GrammarQueries {"]
for key in sorted(queries):
    assert '"""###' not in queries[key]
    sw.append("    static let %s = ###\"\"\"" % key)
    sw.append(queries[key].rstrip("\n"))
    sw.append('"""###')
sw.append("}")
open(os.path.join(root, "Sources", "Nucleon", "GrammarQueries.swift"), "w").write("\n".join(sw) + "\n")
print("Ziele:", ", ".join(t for t, _, _ in targets))
