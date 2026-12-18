import WidgetKit
import SwiftUI
import AppIntents

// Paperhead-widget til hjemmeskærmen: de åbne noter fra bogen, hentet direkte fra hoved-API'et
// (nøglen kommer fra Noegle.swift, samme som app og ur). Tryk på en note → bogen åbner på Åbne-fanen,
// tryk på pennen → Skriv-siden. Fluebenet lukker noten (status udfoert) uden at åbne appen.

let widgetApiBase = "https://lightcrew-api.thomas-5c5.workers.dev"

struct WidgetNote: Identifiable, Hashable {
    let id: Int
    let titel: String
    let kategori: String
    let deadline: String   // ÅÅÅÅ-MM-DD eller tom
    let prioritet: Int
}

enum WidgetAPI {
    static func hentAabne(max: Int = 12) async -> [WidgetNote]? {
        var req = URLRequest(url: URL(string: "\(widgetApiBase)/api/hoved?status=aaben&limit=\(max)")!)
        req.timeoutInterval = 15
        req.setValue("Bearer " + apiNoegle, forHTTPHeaderField: "Authorization")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        return rows.compactMap { r in
            guard let id = r["id"] as? Int ?? Int("\(r["id"] ?? "")") else { return nil }
            let tekst = (r["tekst"] as? String ?? "").replacingOccurrences(of: "\n", with: " ")
            let titel = (r["titel"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            return WidgetNote(id: id,
                              titel: titel.isEmpty ? tekst : titel,
                              kategori: r["kategori"] as? String ?? "",
                              deadline: r["deadline"] as? String ?? "",
                              prioritet: Int("\(r["prioritet"] ?? "2")") ?? 2)
        }
    }

    static func luk(id: Int) async {
        var req = URLRequest(url: URL(string: "\(widgetApiBase)/api/hoved/\(id)")!)
        req.httpMethod = "POST"
        req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer " + apiNoegle, forHTTPHeaderField: "Authorization")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["status": "udfoert", "resultat": "✓ krydset af i widget"])
        _ = try? await URLSession.shared.data(for: req)
    }
}

/// Flueben i widgeten: lukker noten i bogen og genindlæser widgeten.
struct LukNoteIntent: AppIntent {
    static var title: LocalizedStringResource = "Sæt flueben"
    static var description = IntentDescription("Markerer en åben note i Paperhead som udført.")

    @Parameter(title: "Note-id") var id: Int

    init() {}
    init(id: Int) { self.id = id }

    func perform() async throws -> some IntentResult {
        await WidgetAPI.luk(id: id)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

struct PaperheadEntry: TimelineEntry {
    let date: Date
    let noter: [WidgetNote]
    let fejl: Bool
}

struct PaperheadProvider: TimelineProvider {
    static let eksempel = [
        WidgetNote(id: 1, titel: "Lyskæde op", kategori: "To-do", deadline: "", prioritet: 2),
        WidgetNote(id: 2, titel: "Køb chilisovs til Oskar (julegave)", kategori: "Indkøb", deadline: "2026-12-24", prioritet: 2),
        WidgetNote(id: 3, titel: "Mål flamingoplader 43 mm", kategori: "Arbejde", deadline: "", prioritet: 1),
    ]

    func placeholder(in context: Context) -> PaperheadEntry {
        PaperheadEntry(date: .now, noter: Self.eksempel, fejl: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (PaperheadEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { completion(await hent()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PaperheadEntry>) -> Void) {
        Task {
            let entry = await hent()
            let naeste = Calendar.current.date(byAdding: .minute, value: entry.fejl ? 10 : 30, to: .now)!
            completion(Timeline(entries: [entry], policy: .after(naeste)))
        }
    }

    private func hent() async -> PaperheadEntry {
        if let noter = await WidgetAPI.hentAabne() {
            return PaperheadEntry(date: .now, noter: noter, fejl: false)
        }
        return PaperheadEntry(date: .now, noter: [], fejl: true)
    }
}

// ---------- udseende: en side fra bogen ----------
let papir = Color(red: 0xFA / 255, green: 0xF6 / 255, blue: 0xEC / 255)
let blaek = Color(red: 0x2A / 255, green: 0x2A / 255, blue: 0x30 / 255)
let svag = Color(red: 0x8D / 255, green: 0x86 / 255, blue: 0x79 / 255)
let orange = Color(red: 0xE8 / 255, green: 0x82 / 255, blue: 0x0A / 255)

func haandskrift(_ str: CGFloat) -> Font { .custom("Bradley Hand", size: str) }

struct PapirBaggrund: View {
    var body: some View {
        ZStack(alignment: .leading) {
            papir
            // margenstreg som i bogen
            Rectangle().fill(orange.opacity(0.35)).frame(width: 1.5).padding(.leading, 22)
        }
    }
}

struct NoteLinje: View {
    let note: WidgetNote
    var kompakt = false

    var deadlineTekst: String? {
        guard note.deadline.count >= 10 else { return nil }
        let d = note.deadline.suffix(5)   // MM-DD
        return "\(d.suffix(2))/\(d.prefix(2))"
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Button(intent: LukNoteIntent(id: note.id)) {
                Image(systemName: "square")
                    .font(.system(size: 12, weight: .light))
                    .foregroundStyle(note.prioritet <= 1 ? orange : svag)
            }
            .buttonStyle(.plain)
            Link(destination: URL(string: "paperhead://fane/aabne")!) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(note.titel)
                        .font(haandskrift(kompakt ? 14 : 15))
                        .foregroundStyle(blaek)
                        .lineLimit(1)
                    if let d = deadlineTekst {
                        Text(d).font(.system(size: 9, weight: .semibold)).foregroundStyle(orange)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

struct PaperheadWidgetView: View {
    @Environment(\.widgetFamily) var familie
    let entry: PaperheadEntry

    var antalLinjer: Int {
        switch familie {
        case .systemSmall: return 3
        case .systemMedium: return 4
        default: return 10
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Paperhead")
                    .font(.system(size: familie == .systemSmall ? 15 : 17, weight: .bold, design: .serif).italic())
                    .foregroundStyle(blaek)
                Spacer()
                if !entry.noter.isEmpty {
                    Text("\(entry.noter.count) åbne")
                        .font(.system(size: 10, weight: .medium)).foregroundStyle(svag)
                }
                Link(destination: URL(string: "paperhead://fane/skriv")!) {
                    Image(systemName: "pencil.line")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(orange)
                }
            }
            .padding(.bottom, 4)

            if entry.fejl {
                Text("Kunne ikke nå bogen").font(haandskrift(14)).foregroundStyle(svag)
            } else if entry.noter.isEmpty {
                Text("Ingen åbne noter — hovedet er tomt").font(haandskrift(14)).foregroundStyle(svag)
            } else {
                ForEach(entry.noter.prefix(antalLinjer)) { n in
                    NoteLinje(note: n, kompakt: familie == .systemSmall)
                    Divider().overlay(Color.black.opacity(0.06))
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 6)
        .containerBackground(for: .widget) { PapirBaggrund() }
        .widgetURL(URL(string: "paperhead://fane/aabne"))
    }
}

@main
struct PaperheadWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "dk.ditzel.paperhead.aabne", provider: PaperheadProvider()) { entry in
            PaperheadWidgetView(entry: entry)
        }
        .configurationDisplayName("Åbne noter")
        .description("Det der ligger åbent i bogen. Flueben lukker noten, pennen åbner Skriv.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
        .contentMarginsDisabled()
    }
}
