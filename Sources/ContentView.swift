import SwiftUI

private enum PickTarget { case ipa, p12, prov }

struct ContentView: View {
    @State private var ipaURL: URL?
    @State private var p12URL: URL?
    @State private var provURL: URL?
    @State private var password = ""
    @State private var bundleID = ""
    @State private var displayName = ""

    @State private var pickTarget: PickTarget = .ipa
    @State private var showPicker = false

    @State private var isSigning = false
    @State private var logText = ""
    @State private var resultURL: URL?

    var body: some View {
        NavigationStack {
            Form {
                Section("الملفات") {
                    fileRow("ملف IPA", ipaURL, .ipa)
                    fileRow("الشهادة (.p12)", p12URL, .p12)
                    fileRow("ملف provisioning (.mobileprovision)", provURL, .prov)
                    SecureField("كلمة سر الشهادة", text: $password)
                }

                Section("اختياري") {
                    TextField("Bundle ID جديد", text: $bundleID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("اسم التطبيق الجديد", text: $displayName)
                }

                Section {
                    Button {
                        startSigning()
                    } label: {
                        HStack {
                            if isSigning { ProgressView() }
                            Text(isSigning ? "جارٍ التوقيع…" : "وقّع الـ IPA")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(!canSign || isSigning)

                    if let resultURL {
                        ShareLink(item: resultURL) {
                            Label("مشاركة / حفظ الـ IPA الموقّع", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                    }
                }

                if !logText.isEmpty {
                    Section("السجل") {
                        Text(logText)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
            }
            .navigationTitle("XS")
            .fileImporter(isPresented: $showPicker, allowedContentTypes: [.item]) { result in
                handlePick(result)
            }
        }
    }

    private var canSign: Bool {
        ipaURL != nil && p12URL != nil && provURL != nil
    }

    private func fileRow(_ title: String, _ url: URL?, _ target: PickTarget) -> some View {
        Button {
            pickTarget = target
            showPicker = true
        } label: {
            HStack {
                Text(title)
                Spacer()
                Text(url?.lastPathComponent ?? "اختر")
                    .foregroundStyle(url == nil ? .blue : .secondary)
                    .lineLimit(1)
            }
        }
    }

    private func handlePick(_ result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        // Copy into the app sandbox so we keep access after the picker closes.
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("inputs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(url.lastPathComponent)
        try? FileManager.default.removeItem(at: dest)
        do {
            try FileManager.default.copyItem(at: url, to: dest)
        } catch {
            logText = "تعذّر نسخ الملف: \(error.localizedDescription)"
            return
        }
        switch pickTarget {
        case .ipa: ipaURL = dest
        case .p12: p12URL = dest
        case .prov: provURL = dest
        }
    }

    private func startSigning() {
        guard let ipa = ipaURL, let p12 = p12URL, let prov = provURL else { return }
        let request = SignRequest(ipa: ipa, p12: p12, password: password, provision: prov,
                                  bundleID: bundleID.trimmingCharacters(in: .whitespaces),
                                  displayName: displayName.trimmingCharacters(in: .whitespaces))
        isSigning = true
        resultURL = nil
        logText = ""

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let out = try Signer.sign(request) { line in
                    DispatchQueue.main.async { logText += line + "\n" }
                }
                DispatchQueue.main.async {
                    resultURL = out
                    logText += "تم التوقيع بنجاح ✅\n"
                    isSigning = false
                }
            } catch {
                DispatchQueue.main.async {
                    logText += "❌ \(error.localizedDescription)\n"
                    isSigning = false
                }
            }
        }
    }
}
