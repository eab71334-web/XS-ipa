import Foundation
import ZIPFoundation

struct SignRequest {
    var ipa: URL
    var p12: URL
    var password: String
    var provision: URL
    var bundleID: String
    var displayName: String
}

enum SignError: LocalizedError {
    case noApp
    case zsignFailed(Int32, String)

    var errorDescription: String? {
        switch self {
        case .noApp:
            return "لم يتم العثور على ملف .app داخل Payload في الـ IPA"
        case .zsignFailed(let code, let log):
            return "فشل التوقيع (الكود \(code))\n\(log)"
        }
    }
}

enum Signer {
    /// Unzips the IPA, signs the .app folder with zsign, zips it back. Returns the signed IPA URL.
    static func sign(_ r: SignRequest, log: (String) -> Void) throws -> URL {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appendingPathComponent("sign-\(UUID().uuidString)")
        let extract = work.appendingPathComponent("x")
        try fm.createDirectory(at: extract, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: extract) }

        log("فك ضغط الـ IPA…")
        try fm.unzipItem(at: r.ipa, to: extract)

        let payload = extract.appendingPathComponent("Payload")
        guard let app = try fm.contentsOfDirectory(at: payload, includingPropertiesForKeys: nil)
            .first(where: { $0.pathExtension == "app" }) else {
            throw SignError.noApp
        }

        var args = ["zsign", "-k", r.p12.path, "-p", r.password, "-m", r.provision.path]
        if !r.bundleID.isEmpty { args += ["-b", r.bundleID] }
        if !r.displayName.isEmpty { args += ["-n", r.displayName] }
        args.append(app.path)

        log("جارٍ التوقيع…")
        let (code, output) = runZsign(args, workDir: work)
        if !output.isEmpty { log(output) }
        guard code == 0 else { throw SignError.zsignFailed(code, output) }

        let base = r.ipa.deletingPathExtension().lastPathComponent
        let out = work.appendingPathComponent("\(base)-signed.ipa")
        log("ضغط الـ IPA الموقّع…")
        try fm.zipItem(at: payload, to: out, shouldKeepParent: true)
        return out
    }

    /// Calls zsign's entry point and captures what it prints.
    private static func runZsign(_ args: [String], workDir: URL) -> (Int32, String) {
        let logURL = workDir.appendingPathComponent("zsign.log")
        FileManager.default.createFile(atPath: logURL.path, contents: nil)

        fflush(stdout); fflush(stderr)
        let savedOut = dup(STDOUT_FILENO)
        let savedErr = dup(STDERR_FILENO)
        let fd = open(logURL.path, O_WRONLY | O_TRUNC)
        dup2(fd, STDOUT_FILENO)
        dup2(fd, STDERR_FILENO)

        var cArgs: [UnsafeMutablePointer<CChar>?] = args.map { strdup($0) }
        cArgs.append(nil)
        let code = zsign_run(Int32(args.count), &cArgs)
        cArgs.forEach { free($0) }

        fflush(stdout); fflush(stderr)
        dup2(savedOut, STDOUT_FILENO)
        dup2(savedErr, STDERR_FILENO)
        close(savedOut); close(savedErr); close(fd)

        let text = (try? String(contentsOf: logURL, encoding: .utf8)) ?? ""
        return (code, text.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
