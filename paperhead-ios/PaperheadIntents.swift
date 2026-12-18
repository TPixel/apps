import AppIntents
import Foundation

// Siri/Genveje uden genvejs-hack: "Hey Siri, Paperhead" → Siri spørger "Hvad skal i Paperhead?",
// teksten POSTes til hoved-API'et med rute:true (API'et sorterer selv i fane som Skriv-siden),
// og Siri svarer "Gemt i Tracking ✓ · Meditation 20 min · i dag".
// Nøglen kommer fra Noegle.swift (genereres af hovedet-watch/lav-noegle.sh, gitignoreret).

let apiBase = "https://lightcrew-api.thomas-5c5.workers.dev"

enum PaperheadFejl: Error, CustomLocalizedStringResourceConvertible {
    case tom, net, afvist(Int)
    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .tom: return "Der var ingen tekst at gemme."
        case .net: return "Paperhead kunne ikke nå bogen. Prøv igen om lidt."
        case .afvist(let kode): return "Bogen afviste noten (fejl \(kode))."
        }
    }
}

struct GemtNote {
    let fane: String      // fx "tracking"
    let faneNavn: String  // fx "Tracking"
    let note: String      // fx "Meditation 20 min · i dag" (kan være tom)
}

enum PaperheadAPI {
    /// POST /api/hoved med rute:true. Returnerer fanen noten landede i.
    static func gem(_ raaTekst: String, kilde: String) async throws -> GemtNote {
        let tekst = raaTekst.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !tekst.isEmpty else { throw PaperheadFejl.tom }
        var req = URLRequest(url: URL(string: "\(apiBase)/api/hoved")!)
        req.httpMethod = "POST"
        req.timeoutInterval = 20
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer " + apiNoegle, forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: ["tekst": tekst, "kilde": kilde, "rute": true])
        let data: Data, resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: req) } catch { throw PaperheadFejl.net }
        guard let http = resp as? HTTPURLResponse else { throw PaperheadFejl.net }
        guard (200..<300).contains(http.statusCode) else { throw PaperheadFejl.afvist(http.statusCode) }
        let svar = (try? JSONSerialization.jsonObject(with: data) as? [String: Any]) ?? [:]
        return GemtNote(fane: svar["fane"] as? String ?? "aabne",
                        faneNavn: svar["faneNavn"] as? String ?? "Åbne",
                        note: svar["note"] as? String ?? "")
    }
}

struct GemIPaperhead: AppIntent {
    static var title: LocalizedStringResource = "Gem i Paperhead"
    static var description = IntentDescription("Gemmer en note i Paperhead. Bogen sorterer selv noten i den rigtige fane (tracking, opgaver, MC, gaver, links …).")
    static var openAppWhenRun = false

    @Parameter(title: "Note", requestValueDialog: "Hvad skal i Paperhead?")
    var tekst: String

    static var parameterSummary: some ParameterSummary {
        Summary("Gem \(\.$tekst) i Paperhead")
    }

    func perform() async throws -> some IntentResult & ProvidesDialog & ReturnsValue<String> {
        let gemt = try await PaperheadAPI.gem(tekst, kilde: "siri")
        // Appen er måske åben i baggrunden — få bogen til at vise den nye note
        await MainActor.run { NotificationCenter.default.post(name: noteGemtBesked, object: nil) }
        let linje = gemt.note.isEmpty ? "" : " · " + gemt.note
        return .result(value: gemt.faneNavn, dialog: "Gemt i \(gemt.faneNavn) ✓\(linje)")
    }
}

struct PaperheadGenveje: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: GemIPaperhead(),
            phrases: [
                "\(.applicationName)",
                "Gem i \(.applicationName)",
                "Skriv i \(.applicationName)",
                "Ny note i \(.applicationName)",
                "Notér i \(.applicationName)",
            ],
            shortTitle: "Gem note",
            systemImageName: "book.closed")
    }
    static var shortcutTileColor: ShortcutTileColor = .navy
}
