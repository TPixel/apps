import Foundation
import WebKit
import EventKit

// Paperhead-broen — én generel vej fra bogen (JS) til skallen (Swift), delt af Mac- og iOS-appen.
//
//   JS:    window.paperhead.native('kalender.naeste', {dage: 3})  →  Promise
//   Swift: svarer med  paperhead._svar(id, fejl, data)  via evaluateJavaScript.
//
// window.paperhead defineres af et user script ved dokument-start og findes KUN i appen; i
// Safari/PWA er det undefined, så bogen feature-detekterer: typeof window.paperhead?.native==='function'.
// Fejl kommer tilbage som afvist Promise med dansk besked (.message) og en kode (.kode):
//   adgang      → brugeren har ikke givet appen adgang (bogen viser én stille linje)
//   ukendt      → kaldet findes ikke
//   argument    → mangler/forkert parameter
//   findes-ikke → id'et peger ikke på noget
//   liste       → påmindelses-listen findes ikke
//   gem         → EventKit kunne ikke gemme
//
// Kald (første to kilder er Kalender og Påmindelser via EventKit):
//   bro.info                                 → {platform, version, kald:[…]}
//   kalender.naeste      {dage}              → [{id,titel,start,slut,heldag,kalender,farve,sted}]
//   paamindelser.aabne   {liste?}            → [{id,liste,titel,forfald,heldag,prioritet,noter}]
//   paamindelser.fuldfoer{id}                → {ok:true}
//   paamindelser.ny      {liste?,titel,forfald?} → {id,liste}
// Datoer er ISO-8601-strenge (UTC); 'forfald' kan være null.

final class PaperheadBro: NSObject, WKScriptMessageHandler {
    static let navn = "paperhead"
    static let version = 1
    static let kald = ["bro.info", "kalender.naeste", "paamindelser.aabne", "paamindelser.fuldfoer", "paamindelser.ny"]

    /// "mac" eller "ios" — styrer bl.a. om fejlteksten siger Systemindstillinger eller Indstillinger
    let platform: String
    weak var webView: WKWebView?
    private let lager = EKEventStore()
    private let iso = ISO8601DateFormatter()

    init(platform: String) {
        self.platform = platform
        super.init()
    }

    /// Lægger broen på en WKWebViewConfiguration: beskedhåndtering + user script der definerer window.paperhead.
    func installer(paa opsaetning: WKWebViewConfiguration) {
        opsaetning.userContentController.add(self, name: PaperheadBro.navn)
        opsaetning.userContentController.addUserScript(
            WKUserScript(source: PaperheadBro.brugerScript(platform: platform), injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    /// JS-siden af broen. Kører før bogens egen kode, så window.paperhead findes når bogen spørger.
    static func brugerScript(platform: String) -> String {
        let js = """
        (function(){
          if(!(window.webkit&&webkit.messageHandlers&&webkit.messageHandlers.paperhead)) return;
          var n=0, venter={};
          window.paperhead={
            platform:'__PLATFORM__', version:__VERSION__,
            native:function(kald,arg){
              return new Promise(function(ok,nej){
                var id='k'+(++n)+'_'+Date.now();
                venter[id]={ok:ok,nej:nej};
                try{ webkit.messageHandlers.paperhead.postMessage({id:id,kald:String(kald||''),arg:(arg&&typeof arg==='object')?arg:{}}); }
                catch(e){ delete venter[id]; var f=new Error('Broen til appen svarede ikke'); f.kode='bro'; nej(f); }
              });
            },
            _svar:function(id,fejl,data){
              var v=venter[id]; if(!v) return; delete venter[id];
              if(fejl){ var f=new Error(fejl.besked||'Ukendt fejl i appen'); f.kode=fejl.kode||'ukendt'; v.nej(f); }
              else v.ok(data);
            }
          };
        })();
        """
        return js.replacingOccurrences(of: "__PLATFORM__", with: platform)
                 .replacingOccurrences(of: "__VERSION__", with: String(version))
    }

    // MARK: - Selvtest uden at ændre bogen
    // Start appen med  -brotest kalender.naeste [-broarg '{"dage":3}']  → efter load kaldes broen fra
    // JS-siden (som bogen ville gøre) og svaret logges med NSLog ("PaperheadBro test …").
    // Mac: open -n Paperhead.app --args -brotest paamindelser.aabne
    // iOS: xcrun simctl launch "iPhone 17 Pro" dk.ditzel.paperhead -brotest kalender.naeste
    //      xcrun simctl spawn "iPhone 17 Pro" log show --last 2m --predicate 'eventMessage CONTAINS "PaperheadBro test"'
    func selvtest() {
        guard let kald = UserDefaults.standard.string(forKey: "brotest"), !kald.isEmpty, let webView = webView else { return }
        // -broarg '{"dage":3}' går tabt i UserDefaults (JSON i {} tolkes som plist og fejler) — læs argumentet råt
        var arg = "{}"
        let argv = CommandLine.arguments
        if let i = argv.firstIndex(of: "-broarg"), i + 1 < argv.count { arg = argv[i + 1] }
        let js = """
        if(!(window.paperhead&&typeof paperhead.native==='function')) return 'FEJL: window.paperhead findes ikke';
        let a={}; try{ a=JSON.parse(arg) }catch(e){ return 'FEJL: broarg er ikke JSON' }
        try{ return JSON.stringify(await paperhead.native(kald,a)) }catch(e){ return 'FEJL '+e.kode+': '+e.message }
        """
        webView.callAsyncJavaScript(js, arguments: ["kald": kald, "arg": arg], in: nil, in: .page) { r in
            let svar: String
            switch r {
            case .success(let v): svar = (v as? String) ?? String(describing: v ?? "null")
            case .failure(let e): svar = "FEJL (JS): \(e.localizedDescription)"
            }
            NSLog("PaperheadBro test %@ %@ → %@", kald, arg, svar)
        }
    }

    // MARK: - Besked ind, svar ud

    enum Resultat {
        case ok(Any)
        case fejl(String, kode: String)
    }

    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard m.name == PaperheadBro.navn,
              let d = m.body as? [String: Any],
              let id = d["id"] as? String else { return }
        let kald = d["kald"] as? String ?? ""
        let arg = d["arg"] as? [String: Any] ?? [:]
        haandter(kald, arg) { [weak self] resultat in
            DispatchQueue.main.async { self?.svar(id, resultat) }
        }
    }

    private func svar(_ id: String, _ r: Resultat) {
        var fejl: Any = NSNull(), data: Any = NSNull()
        switch r {
        case .ok(let d): data = d
        case .fejl(let besked, let kode): fejl = ["besked": besked, "kode": kode]
        }
        guard JSONSerialization.isValidJSONObject([id, fejl, data]),
              let json = try? JSONSerialization.data(withJSONObject: [id, fejl, data]),
              let tekst = String(data: json, encoding: .utf8) else {
            let nød = "[\"\(id)\",{\"besked\":\"Svaret kunne ikke pakkes\",\"kode\":\"svar\"},null]"
            webView?.evaluateJavaScript("window.paperhead&&paperhead._svar.apply(null,\(nød))", completionHandler: nil)
            return
        }
        webView?.evaluateJavaScript("window.paperhead&&paperhead._svar.apply(null,\(tekst))", completionHandler: nil)
    }

    // MARK: - Kaldene

    private func haandter(_ kald: String, _ arg: [String: Any], _ faerdig: @escaping (Resultat) -> Void) {
        switch kald {
        case "bro.info":
            faerdig(.ok(["platform": platform, "version": PaperheadBro.version, "kald": PaperheadBro.kald]))
        case "kalender.naeste":
            medAdgang(.event, faerdig) { [self] in faerdig(.ok(kalenderNaeste(arg))) }
        case "paamindelser.aabne":
            medAdgang(.reminder, faerdig) { [self] in paamindelserAabne(arg, faerdig) }
        case "paamindelser.fuldfoer":
            medAdgang(.reminder, faerdig) { [self] in faerdig(paamindelseFuldfoer(arg)) }
        case "paamindelser.ny":
            medAdgang(.reminder, faerdig) { [self] in faerdig(paamindelseNy(arg)) }
        default:
            faerdig(.fejl("Ukendt kald: \(kald)", kode: "ukendt"))
        }
    }

    // MARK: - Adgang (spørger første gang; derefter huskes svaret af systemet)

    private var indstillinger: String { platform == "mac" ? "Systemindstillinger" : "Indstillinger" }

    private func medAdgang(_ type: EKEntityType, _ faerdig: @escaping (Resultat) -> Void, _ saa: @escaping () -> Void) {
        let navn = type == .event ? "Kalender" : "Påmindelser"
        let afvist = Resultat.fejl("Giv Paperhead adgang til \(navn) i \(indstillinger)", kode: "adgang")
        let status = EKEventStore.authorizationStatus(for: type)
        var harAdgang = status == .authorized
        if #available(macOS 14.0, iOS 17.0, *) { harAdgang = harAdgang || status == .fullAccess }
        if harAdgang { saa(); return }
        guard status == .notDetermined else { faerdig(afvist); return }

        let svaret: (Bool, Error?) -> Void = { [weak self] ok, _ in
            guard ok else { faerdig(afvist); return }
            self?.lager.reset()
            saa()
        }
        if #available(macOS 14.0, iOS 17.0, *) {
            if type == .event { lager.requestFullAccessToEvents(completion: svaret) }
            else { lager.requestFullAccessToReminders(completion: svaret) }
        } else {
            lager.requestAccess(to: type, completion: svaret)
        }
    }

    // MARK: - Kalender

    private func kalenderNaeste(_ arg: [String: Any]) -> [[String: Any]] {
        let dage = max(1, min(60, (arg["dage"] as? NSNumber)?.intValue ?? 3))
        let kal = Calendar.current
        let nu = Date()
        let slut = kal.date(byAdding: .day, value: dage, to: kal.startOfDay(for: nu)) ?? nu.addingTimeInterval(Double(dage) * 86400)
        let pred = lager.predicateForEvents(withStart: nu, end: slut, calendars: nil)
        let events = lager.events(matching: pred).sorted { $0.compareStartDate(with: $1) == .orderedAscending }
        return events.map { e in
            [
                "id": e.eventIdentifier ?? "",
                "titel": e.title ?? "",
                "start": iso.string(from: e.startDate),
                "slut": iso.string(from: e.endDate),
                "heldag": e.isAllDay,
                "kalender": e.calendar?.title ?? "",
                "farve": farveHex(e.calendar),
                "sted": e.location ?? ""
            ]
        }
    }

    private func farveHex(_ kalender: EKCalendar?) -> String {
        guard let kalender = kalender else { return "" }
        #if canImport(UIKit)
        let cg: CGColor? = kalender.cgColor
        #else
        let cg: CGColor? = kalender.color?.cgColor
        #endif
        guard let c = cg,
              let srgb = CGColorSpace(name: CGColorSpace.sRGB),
              let k = c.converted(to: srgb, intent: .defaultIntent, options: nil),
              let dele = k.components, dele.count >= 3 else { return "" }
        let r = Int((dele[0] * 255).rounded()), g = Int((dele[1] * 255).rounded()), b = Int((dele[2] * 255).rounded())
        return String(format: "#%02X%02X%02X", r, g, b)
    }

    // MARK: - Påmindelser

    private func paamindelserAabne(_ arg: [String: Any], _ faerdig: @escaping (Resultat) -> Void) {
        var kalendere: [EKCalendar]? = nil
        if let liste = arg["liste"] as? String, !liste.isEmpty {
            let fundet = lager.calendars(for: .reminder).filter { $0.title.caseInsensitiveCompare(liste) == .orderedSame }
            guard !fundet.isEmpty else { faerdig(.fejl("Listen »\(liste)« findes ikke i Påmindelser", kode: "liste")); return }
            kalendere = fundet
        }
        let pred = lager.predicateForIncompleteReminders(withDueDateStarting: nil, ending: nil, calendars: kalendere)
        lager.fetchReminders(matching: pred) { [self] liste in
            let kal = Calendar.current
            let rækker: [(dato: Date?, pri: Int, data: [String: Any])] = (liste ?? []).map { r in
                let dc = r.dueDateComponents
                let dato = dc.flatMap { kal.date(from: $0) }
                let heldag = dc != nil && dc?.hour == nil
                let pri = r.priority == 0 ? 10 : r.priority
                let data: [String: Any] = [
                    "id": r.calendarItemIdentifier,
                    "liste": r.calendar?.title ?? "",
                    "titel": r.title ?? "",
                    "forfald": dato.map { iso.string(from: $0) } as Any? ?? NSNull(),
                    "heldag": heldag,
                    "prioritet": r.priority,
                    "noter": r.notes ?? ""
                ]
                return (dato, pri, data)
            }
            // nærmeste forfald først (uden forfald sidst), derefter prioritet (1 = højest, 0 = ingen → sidst)
            let sorteret = rækker.sorted { a, b in
                switch (a.dato, b.dato) {
                case let (x?, y?) where x != y: return x < y
                case (nil, .some): return false
                case (.some, nil): return true
                default: return a.pri < b.pri
                }
            }
            faerdig(.ok(sorteret.map { $0.data }))
        }
    }

    private func paamindelseFuldfoer(_ arg: [String: Any]) -> Resultat {
        guard let id = arg["id"] as? String, !id.isEmpty else { return .fejl("Mangler id på påmindelsen", kode: "argument") }
        guard let r = lager.calendarItem(withIdentifier: id) as? EKReminder else { return .fejl("Påmindelsen blev ikke fundet", kode: "findes-ikke") }
        r.isCompleted = true
        do { try lager.save(r, commit: true) } catch { return .fejl("Påmindelsen kunne ikke gemmes: \(error.localizedDescription)", kode: "gem") }
        return .ok(["ok": true, "id": id])
    }

    private func paamindelseNy(_ arg: [String: Any]) -> Resultat {
        guard let titel = (arg["titel"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !titel.isEmpty else {
            return .fejl("Mangler titel på påmindelsen", kode: "argument")
        }
        var kalender = lager.defaultCalendarForNewReminders()
        if let liste = arg["liste"] as? String, !liste.isEmpty {
            guard let fundet = lager.calendars(for: .reminder).first(where: { $0.title.caseInsensitiveCompare(liste) == .orderedSame }) else {
                return .fejl("Listen »\(liste)« findes ikke i Påmindelser", kode: "liste")
            }
            kalender = fundet
        }
        guard let kal = kalender else { return .fejl("Ingen påmindelses-liste at gemme i", kode: "liste") }
        let r = EKReminder(eventStore: lager)
        r.calendar = kal
        r.title = titel
        if let noter = arg["noter"] as? String, !noter.isEmpty { r.notes = noter }
        if let pri = (arg["prioritet"] as? NSNumber)?.intValue, (0...9).contains(pri) { r.priority = pri }
        if let tekst = arg["forfald"] as? String, !tekst.isEmpty {
            guard let (dato, medTid) = parseDato(tekst) else { return .fejl("Forfald skal være en dato (ÅÅÅÅ-MM-DD eller ISO-8601)", kode: "argument") }
            var dele: Set<Calendar.Component> = [.year, .month, .day]
            if medTid { dele.formUnion([.hour, .minute]) }
            r.dueDateComponents = Calendar.current.dateComponents(dele, from: dato)
            if medTid { r.addAlarm(EKAlarm(absoluteDate: dato)) } // ellers kommer der ingen besked på klokkeslættet
        }
        do { try lager.save(r, commit: true) } catch { return .fejl("Påmindelsen kunne ikke gemmes: \(error.localizedDescription)", kode: "gem") }
        return .ok(["id": r.calendarItemIdentifier, "liste": kal.title])
    }

    /// "2026-12-24" → (dato, medTid: false); "2026-12-24T15:00" / ISO-8601 → (dato, medTid: true)
    private func parseDato(_ tekst: String) -> (Date, Bool)? {
        if let d = iso.date(from: tekst) { return (d, true) }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = .current
        for (format, medTid) in [("yyyy-MM-dd'T'HH:mm:ss", true), ("yyyy-MM-dd'T'HH:mm", true), ("yyyy-MM-dd HH:mm", true), ("yyyy-MM-dd", false)] {
            f.dateFormat = format
            if let d = f.date(from: tekst) { return (d, medTid) }
        }
        return nil
    }
}
