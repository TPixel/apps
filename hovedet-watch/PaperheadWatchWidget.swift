import WidgetKit
import SwiftUI

// Paperhead på urskiven: komplikationer (cirkel, hjørne, én linje, rektangel/Smart Stack) med de åbne
// noter fra bogen, hentet direkte fra hoved-API'et (nøglen fra Noegle.swift, samme som app og ur).
// Tryk på komplikationen åbner ur-appen. Opdateres hver halve time og når ur-appen har sendt en note.

let urApiBase = "https://lightcrew-api.thomas-5c5.workers.dev"

struct UrNote: Identifiable, Hashable {
    let id: Int
    let titel: String
    let deadline: String   // ÅÅÅÅ-MM-DD eller tom
    let prioritet: Int
}

enum UrAPI {
    static func hentAabne(max: Int = 30) async -> [UrNote]? {
        var req = URLRequest(url: URL(string: "\(urApiBase)/api/hoved?status=aaben&limit=\(max)")!)
        req.timeoutInterval = 15
        req.setValue("Bearer " + apiNoegle, forHTTPHeaderField: "Authorization")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let rows = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
        let noter: [UrNote] = rows.compactMap { r in
            guard let id = r["id"] as? Int ?? Int("\(r["id"] ?? "")") else { return nil }
            let tekst = (r["tekst"] as? String ?? "").replacingOccurrences(of: "\n", with: " ")
            let titel = (r["titel"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            return UrNote(id: id,
                          titel: titel.isEmpty ? tekst : titel,
                          deadline: r["deadline"] as? String ?? "",
                          prioritet: Int("\(r["prioritet"] ?? "2")") ?? 2)
        }
        // deadline først (ældste øverst), så prioritet, så nyeste
        return noter.sorted {
            if $0.deadline.isEmpty != $1.deadline.isEmpty { return !$0.deadline.isEmpty }
            if !$0.deadline.isEmpty && $0.deadline != $1.deadline { return $0.deadline < $1.deadline }
            if $0.prioritet != $1.prioritet { return $0.prioritet < $1.prioritet }
            return $0.id > $1.id
        }
    }
}

struct UrEntry: TimelineEntry {
    let date: Date
    let noter: [UrNote]?   // nil = kunne ikke hente
}

struct UrProvider: TimelineProvider {
    func placeholder(in context: Context) -> UrEntry {
        UrEntry(date: .now, noter: [
            UrNote(id: 1, titel: "Ring til Martin om pony clamps", deadline: idag(), prioritet: 1),
            UrNote(id: 2, titel: "Køb pærer til lyskæden", deadline: "", prioritet: 2),
            UrNote(id: 3, titel: "Mål flamingoplader 43 mm", deadline: "", prioritet: 2),
        ])
    }
    func getSnapshot(in context: Context, completion: @escaping (UrEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { completion(UrEntry(date: .now, noter: await UrAPI.hentAabne())) }
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<UrEntry>) -> Void) {
        Task {
            let e = UrEntry(date: .now, noter: await UrAPI.hentAabne())
            completion(Timeline(entries: [e], policy: .after(.now.addingTimeInterval(30 * 60))))
        }
    }
}

// MARK: - hjælpere
func idag() -> String {
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; return f.string(from: .now)
}
/// "i dag", "i morgen", "man 9/12" eller "" — og om fristen er overskredet
func fristTekst(_ d: String) -> (tekst: String, over: Bool) {
    guard !d.isEmpty else { return ("", false) }
    let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd"; f.locale = Locale(identifier: "da_DK")
    guard let dato = f.date(from: d) else { return (d, false) }
    let start = Calendar.current.startOfDay(for: .now)
    let dage = Calendar.current.dateComponents([.day], from: start, to: Calendar.current.startOfDay(for: dato)).day ?? 0
    if dage < 0 { return ("overskredet", true) }
    if dage == 0 { return ("i dag", false) }
    if dage == 1 { return ("i morgen", false) }
    let k = DateFormatter(); k.locale = Locale(identifier: "da_DK"); k.dateFormat = "EEE d/M"
    return (k.string(from: dato), false)
}

// MARK: - visninger
struct UrWidgetView: View {
    @Environment(\.widgetFamily) var familie
    let entry: UrEntry

    var noter: [UrNote] { entry.noter ?? [] }
    var antal: Int { noter.count }
    var idagAntal: Int { noter.filter { !$0.deadline.isEmpty && $0.deadline <= idag() }.count }

    var body: some View {
        Group {
            switch familie {
            case .accessoryCircular: cirkel
            case .accessoryCorner: hjoerne
            case .accessoryInline: linje
            default: rektangel
            }
        }
        .containerBackground(for: .widget) { Color.clear }
    }

    var cirkel: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: -2) {
                Image(systemName: "book.closed.fill").font(.caption2)
                Text(entry.noter == nil ? "–" : "\(antal)")
                    .font(.system(.title3, design: .rounded).bold())
                    .minimumScaleFactor(0.6)
            }
            .widgetAccentable()
        }
    }

    var hjoerne: some View {
        Text(entry.noter == nil ? "–" : "\(antal)")
            .font(.system(.title2, design: .rounded).bold())
            .widgetAccentable()
            .widgetLabel {
                Text(idagAntal > 0 ? "\(idagAntal) i dag" : "åbne noter")
            }
    }

    var linje: some View {
        if entry.noter == nil {
            Text("Paperhead: ingen forbindelse")
        } else if let n = noter.first {
            Text("\(Image(systemName: "book.closed.fill")) \(antal) · \(n.titel)")
        } else {
            Text("\(Image(systemName: "book.closed.fill")) Bogen er tom")
        }
    }

    var rektangel: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "book.closed.fill").font(.caption2)
                Text("PAPERHEAD").font(.caption2.bold()).tracking(1)
                Spacer()
                Text(entry.noter == nil ? "–" : "\(antal) åbne").font(.caption2)
            }
            .widgetAccentable()
            if entry.noter == nil {
                Text("Ingen forbindelse").font(.footnote).foregroundStyle(.secondary)
            } else if noter.isEmpty {
                Text("Bogen er tom ✓").font(.footnote).foregroundStyle(.secondary)
            } else {
                ForEach(noter.prefix(2)) { n in
                    let frist = fristTekst(n.deadline)
                    HStack(spacing: 4) {
                        Text(n.prioritet <= 1 ? "!" : "·").font(.footnote.bold())
                        Text(n.titel).font(.footnote).lineLimit(1)
                        if !frist.tekst.isEmpty {
                            Spacer(minLength: 2)
                            Text(frist.tekst).font(.caption2).foregroundStyle(frist.over ? .red : .secondary)
                        }
                    }
                }
            }
        }
    }
}

struct PaperheadUrWidget: Widget {
    let kind = "PaperheadUrWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UrProvider()) { e in UrWidgetView(entry: e) }
            .configurationDisplayName("Paperhead")
            .description("Åbne noter fra bogen — tryk for at skrive en ny.")
            .supportedFamilies([.accessoryCircular, .accessoryCorner, .accessoryInline, .accessoryRectangular])
    }
}

@main
struct PaperheadWatchWidgetBundle: WidgetBundle {
    var body: some Widget { PaperheadUrWidget() }
}
