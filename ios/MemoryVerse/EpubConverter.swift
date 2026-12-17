import Foundation
import WebKit

/// Turns a Latter-day Saint scripture e-book into .scripturepack files, using the converter from word-aligned
/// in a web view that is never shown. Nothing leaves the phone.
@MainActor
final class EpubConverter: NSObject, WKNavigationDelegate {
    private var web: WKWebView?
    private var loaded: CheckedContinuation<Void, Error>?

    func convert(_ epub: Data) async throws -> [(id: String, data: Data)] {
        guard let page = Bundle.main.url(forResource: "converter", withExtension: "html") else { throw PackError.converter("The converter is missing from this build.") }
        let view = WKWebView(frame: .zero)
        view.navigationDelegate = self
        web = view
        defer { web = nil }
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            loaded = c
            view.loadFileURL(page, allowingReadAccessTo: Bundle.main.bundleURL)
        }
        let script = """
        const bin = atob(b64); const u8 = new Uint8Array(bin.length);
        for (let i = 0; i < bin.length; i++) u8[i] = bin.charCodeAt(i);
        let r;
        try { r = await Lds2Biblepack.convert([u8.buffer]); } catch (e) { throw new Error(String(e && e.message || e)); }
        if (!r || !r.packs || !r.packs.length) throw new Error("This e-book has no Latter-day Saint scripture MemoryVerse knows how to read.");
        const out = [];
        for (const p of r.packs) {
          const bytes = await Lds2Biblepack.pack(p);
          let s = ""; const CH = 0x8000;
          for (let i = 0; i < bytes.length; i += CH) s += String.fromCharCode.apply(null, bytes.subarray(i, i + CH));
          out.push({ id: p.manifest.id, b64: btoa(s) });
        }
        return out;
        """
        do {
            let result = try await view.callAsyncJavaScript(script, arguments: ["b64": epub.base64EncodedString()], in: nil, contentWorld: .page)
            guard let list = result as? [[String: Any]] else { throw PackError.converter("The converter gave no packs.") }
            return list.compactMap { item in
                guard let id = item["id"] as? String, let b64 = item["b64"] as? String, let d = Data(base64Encoded: b64) else { return nil }
                return (id, d)
            }
        } catch let e as PackError { throw e }
        catch {
            let m = (error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String ?? error.localizedDescription
            throw PackError.converter(m)
        }
    }

    nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { Task { @MainActor in self.loaded?.resume(); self.loaded = nil } }
    nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { Task { @MainActor in self.loaded?.resume(throwing: error); self.loaded = nil } }
    nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { Task { @MainActor in self.loaded?.resume(throwing: error); self.loaded = nil } }
}
