import Foundation

/// Markierungen für geänderte Zeilen (Randspalte) über `git diff --unified=0 HEAD`.
enum GitDiff {
    private static let gitPath = "/usr/bin/git"

    static func marks(for url: URL, completion: @escaping ([Int: Document.GitMark]) -> Void) {
        // In der Sandbox darf Nucleon `git` nicht starten: dort gibt es keine Markierungen in der Randspalte.
        guard !Sandbox.isActive, FileManager.default.isExecutableFile(atPath: gitPath) else { return }
        DispatchQueue.global(qos: .utility).async {
            let result = run(url)
            DispatchQueue.main.async { completion(result) }
        }
    }

    /// Führt `git` aus und gibt die getrimmte Ausgabe zurück (`nil` bei Fehler).
    static func git(_ arguments: [String], in directory: URL) -> String? {
        guard !Sandbox.isActive, FileManager.default.isExecutableFile(atPath: gitPath) else { return nil }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: gitPath)
        process.arguments = ["-C", directory.path] + arguments
        process.environment = ["GIT_OPTIONAL_LOCKS": "0", "LC_ALL": "C", "PATH": "/usr/bin:/bin", "HOME": NSHomeDirectory()]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, let text = String(data: data, encoding: .utf8) else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Link auf die Datei bei GitHub (Branch oder Commit, optional mit Zeile).
    static func githubURL(for file: URL, line: Int?) -> URL? {
        let directory = file.deletingLastPathComponent()
        var found: (remote: String, top: String, branch: String)?
        if let remote = git(["remote", "get-url", "origin"], in: directory),
           let top = git(["rev-parse", "--show-toplevel"], in: directory),
           let branch = git(["rev-parse", "--abbrev-ref", "HEAD"], in: directory) {
            found = (remote, top, branch)
        } else {
            found = nativeInfo(from: directory)   // ohne `git` (Sandbox oder keine Entwicklerwerkzeuge)
        }
        guard let found else { return nil }
        var remote = found.remote
        let top = found.top
        let branch = found.branch

        if remote.hasPrefix("git@github.com:") { remote = "https://github.com/" + remote.dropFirst("git@github.com:".count) }
        else if remote.hasPrefix("ssh://git@github.com/") { remote = "https://github.com/" + remote.dropFirst("ssh://git@github.com/".count) }
        if remote.hasSuffix(".git") { remote.removeLast(4) }
        guard remote.hasPrefix("https://github.com/") else { return nil }

        let relative = file.path.hasPrefix(top + "/") ? String(file.path.dropFirst(top.count + 1)) : file.lastPathComponent
        let encoded = relative.split(separator: "/").map {
            String($0).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String($0)
        }.joined(separator: "/")
        let ref = branch == "HEAD" ? (git(["rev-parse", "HEAD"], in: directory) ?? branch) : branch
        return URL(string: "\(remote)/blob/\(ref)/\(encoded)" + (line.map { "#L\($0)" } ?? ""))
    }

    /// Liest Remote und Branch direkt aus `.git/config` und `.git/HEAD`, ohne `git` zu starten.
    private static func nativeInfo(from directory: URL) -> (remote: String, top: String, branch: String)? {
        var dir = directory.standardizedFileURL
        var gitDir: URL?
        for _ in 0..<40 {
            let candidate = dir.appendingPathComponent(".git", isDirectory: true)
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: candidate.path, isDirectory: &isDir), isDir.boolValue { gitDir = candidate; break }
            let parent = dir.deletingLastPathComponent()
            if parent.path == dir.path { break }
            dir = parent
        }
        guard let gitDir,
              let config = try? String(contentsOf: gitDir.appendingPathComponent("config"), encoding: .utf8),
              let head = try? String(contentsOf: gitDir.appendingPathComponent("HEAD"), encoding: .utf8) else { return nil }

        var inOrigin = false
        var remote: String?
        for raw in config.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("[") { inOrigin = line.replacingOccurrences(of: " ", with: "") == "[remote\"origin\"]" }
            else if inOrigin, line.hasPrefix("url") {
                let parts = line.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                if parts.count == 2, parts[0] == "url" { remote = parts[1]; break }
            }
        }
        let trimmedHead = head.trimmingCharacters(in: .whitespacesAndNewlines)
        let branch = trimmedHead.hasPrefix("ref: refs/heads/") ? String(trimmedHead.dropFirst("ref: refs/heads/".count)) : trimmedHead
        guard let remote, !branch.isEmpty else { return nil }
        return (remote, dir.path, branch)
    }

    private static func run(_ url: URL) -> [Int: Document.GitMark] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: gitPath)
        process.arguments = ["-C", url.deletingLastPathComponent().path,
                             "diff", "--no-color", "--no-ext-diff", "--unified=0", "HEAD", "--", url.lastPathComponent]
        process.environment = ["GIT_OPTIONAL_LOCKS": "0", "LC_ALL": "C", "PATH": "/usr/bin:/bin"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return [:] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0, let output = String(data: data, encoding: .utf8) else { return [:] }
        return parse(output)
    }

    static func parse(_ diff: String) -> [Int: Document.GitMark] {
        guard let regex = try? NSRegularExpression(pattern: #"^@@ -(\d+)(?:,(\d+))? \+(\d+)(?:,(\d+))? @@"#) else { return [:] }
        var marks: [Int: Document.GitMark] = [:]
        for line in diff.split(separator: "\n") where line.hasPrefix("@@") {
            let s = String(line)
            let ns = s as NSString
            guard let m = regex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { continue }
            func number(_ i: Int, default d: Int) -> Int {
                let r = m.range(at: i)
                return r.location == NSNotFound ? d : (Int(ns.substring(with: r)) ?? d)
            }
            let oldCount = number(2, default: 1)
            let start = number(3, default: 1)
            let newCount = number(4, default: 1)
            if newCount == 0 {
                marks[max(start, 1)] = .deleted
            } else {
                let kind: Document.GitMark = oldCount == 0 ? .added : .modified
                for l in start..<(start + newCount) { marks[l] = kind }
            }
        }
        return marks
    }
}
