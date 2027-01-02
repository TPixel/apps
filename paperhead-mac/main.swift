import Cocoa
import WebKit
import UniformTypeIdentifiers

// Paperhead — bogen (hoved-bog.html) svævende på skrivebordet: vinduet er gennemsigtigt
// og uden titellinje. Flyt det ved at trække i den gennemsigtige kant om bogen, eller
// hvor som helst i bogen med ⌥ (alt) holdt nede. Træk i vinduets kant for at ændre
// størrelse: bogen skalerer med (CSS-layoutet er 542 x 720 — bog + fane-kant).
// Adgangsnøglen (Noegle.swift, genereret af byg.sh) lægges i bogens localStorage
// første gang, så den ikke spørger efter nøglen.
// Broen (../paperhead-bro/PaperheadBro.swift) giver bogen window.paperhead.native(...) →
// Kalender og Påmindelser via EventKit; tilladelses-teksterne står i Info.plist.

// Til test af en lokal udgave af bogen (fx inden push): start `python3 -m http.server 8765` i ~/apps og kør
//   open -n Paperhead.app --args -bog http://localhost:8765/hoved-bog.html
let bogURL = URL(string: UserDefaults.standard.string(forKey: "bog") ?? "") ?? URL(string: "https://tpixel.github.io/apps/hoved-bog.html")!
let bogBaggrund = NSColor(srgbRed: 0x0C / 255.0, green: 0x0C / 255.0, blue: 0x12 / 255.0, alpha: 1.0)

/* Web-visning der lader vinduet flytte: tryk uden for bogen (bogen melder sin rektangel via
   'bogRekt'-beskeder), eller med ⌥ holdt nede, sendes videre som vindues-træk. */
final class BogWebView: WKWebView {
    var bogRekt = CGRect.zero   // CSS-px: bog + fane-kant (tom = ukendt → alt er bog)
    override init(frame: CGRect, configuration: WKWebViewConfiguration) { super.init(frame: frame, configuration: configuration) }
    required init?(coder: NSCoder) { fatalError() }
    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let z = max(pageZoom, 0.01)
        let yFraTop = isFlipped ? p.y : bounds.height - p.y
        let css = CGPoint(x: p.x / z, y: yFraTop / z)
        let udenfor = !bogRekt.isEmpty && !bogRekt.insetBy(dx: -3, dy: -3).contains(css)
        if udenfor || event.modifierFlags.contains(.option) { window?.performDrag(with: event); return }
        super.mouseDown(with: event)
    }
}

let grundBredde: CGFloat = 542, grundHoejde: CGFloat = 720

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    var vindue: NSWindow!
    var webView: BogWebView!
    let bro = PaperheadBro(platform: "mac")   // JS ↔ Swift: kalender, påmindelser …

    func applicationDidFinishLaunching(_ note: Notification) {
        let opsaetning = WKWebViewConfiguration()
        opsaetning.websiteDataStore = .default() // localStorage m.m. persisterer
        opsaetning.applicationNameForUserAgent = "HovedetMac" // bogen viser "Mac-app" på omslaget

        if let json = try? JSONSerialization.data(withJSONObject: [apiNoegle]),
           let liste = String(data: json, encoding: .utf8) {
            let js = "try{if(!localStorage.getItem('kontaktNoegle'))localStorage.setItem('kontaktNoegle',\(liste)[0])}catch(e){}"
            opsaetning.userContentController.addUserScript(
                WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        bro.installer(paa: opsaetning) // definerer window.paperhead KUN her i appen

        // bogen melder løbende hvor den ligger (CSS-px), så tryk uden for den kan flytte vinduet
        opsaetning.userContentController.add(self, name: "bogRekt")
        let rektJs = """
        (function(){ if(!(window.webkit&&webkit.messageHandlers&&webkit.messageHandlers.bogRekt)) return; let sidst='';
          function r(el){ if(!el) return null; const b=el.getBoundingClientRect(); return (b.width&&b.height)?[b.left,b.top,b.width,b.height]:null; }
          function uni(a,b){ if(!a) return b; if(!b) return a; const x=Math.min(a[0],b[0]), y=Math.min(a[1],b[1]);
            return [x,y,Math.max(a[0]+a[2],b[0]+b[2])-x,Math.max(a[1]+a[3],b[1]+b[3])-y]; }
          function tick(){ let bog=r(document.querySelector('.bogholder')); bog=uni(bog,r(document.getElementById('faner'))); bog=uni(bog,r(document.getElementById('gfaner')));
            if(!bog) return; const s=JSON.stringify(bog); if(s!==sidst){ sidst=s; webkit.messageHandlers.bogRekt.postMessage(bog); } }
          setInterval(tick,400); window.addEventListener('resize',tick); document.addEventListener('DOMContentLoaded',tick); })();
        """
        opsaetning.userContentController.addUserScript(
            WKUserScript(source: rektJs, injectionTime: .atDocumentEnd, forMainFrameOnly: true))

        webView = BogWebView(frame: .zero, configuration: opsaetning)
        bro.webView = webView
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsMagnification = true
        webView.underPageBackgroundColor = .clear
        webView.setValue(false, forKey: "drawsBackground") // gennemsigtigt bag siden (siden selv er transparent i Mac-appen)

        vindue = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 542, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        vindue.title = "Paperhead"
        vindue.appearance = NSAppearance(named: .darkAqua)
        vindue.isOpaque = false
        vindue.backgroundColor = .clear          // kun bogen ses — resten er skrivebordet
        vindue.hasShadow = false                  // ingen vinduesskygge og ingen mørk kant om bogen
        vindue.titlebarAppearsTransparent = true
        vindue.titleVisibility = .hidden
        vindue.isMovableByWindowBackground = true // træk i bogen for at flytte den
        vindue.standardWindowButton(.zoomButton)?.isHidden = true
        vindue.minSize = NSSize(width: 300, height: 400)
        vindue.contentView = webView
        vindue.delegate = self
        vindue.isReleasedWhenClosed = false
        vindue.center()
        vindue.setFrameAutosaveName("PaperheadVindue") // husker position/størrelse
        vindue.makeKeyAndOrderFront(nil)

        NSApp.activate(ignoringOtherApps: true)
        webView.load(URLRequest(url: bogURL))
        tilpasZoom()
    }

    // Bogen fylder vinduet: CSS-layoutet er 542 x 720, så siden zoomes til den mindste af de to skalaer.
    func tilpasZoom() {
        guard let v = vindue else { return }
        let s = v.contentView?.bounds.size ?? v.frame.size
        let z = max(0.3, min(s.width / grundBredde, s.height / grundHoejde))
        if abs(webView.pageZoom - z) > 0.001 { webView.pageZoom = z }
    }
    func windowDidResize(_ notification: Notification) { tilpasZoom() }

    // bogens rektangel (CSS-px) fra siden
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard m.name == "bogRekt", let a = m.body as? [Double], a.count == 4 else { return }
        webView.bogRekt = CGRect(x: a[0], y: a[1], width: a[2], height: a[3])
    }

    // Luk appen når vinduet lukkes
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    // Klik på Dock-ikonet mens vinduet er lukket → vis det igen
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { vindue.makeKeyAndOrderFront(nil) }
        return true
    }

    // Bogen er indlæst → kør evt. selvtest af broen (-brotest <kald>, se PaperheadBro.swift)
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { bro.selvtest() }

    // Hvis siden fejler (fx ingen net ved opstart) → prøv igen efter 2 sek.
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { webView.load(URLRequest(url: bogURL)) }
    }

    // Links der peger ud af bogen åbnes i standardbrowseren
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.navigationType == .linkActivated,
           let url = navigationAction.request.url,
           url.host != bogURL.host {
            NSWorkspace.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    // target="_blank" → standardbrowseren
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url { NSWorkspace.shared.open(url) }
        return nil
    }

    // JS alert/confirm (bogen bruger confirm ved sletning)
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let boks = NSAlert()
        boks.messageText = message
        boks.addButton(withTitle: "OK")
        boks.runModal()
        completionHandler()
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let boks = NSAlert()
        boks.messageText = message
        boks.addButton(withTitle: "OK")
        boks.addButton(withTitle: "Annuller")
        completionHandler(boks.runModal() == .alertFirstButtonReturn)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let boks = NSAlert()
        boks.messageText = prompt
        boks.addButton(withTitle: "OK")
        boks.addButton(withTitle: "Annuller")
        let felt = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        felt.stringValue = defaultText ?? ""
        boks.accessoryView = felt
        completionHandler(boks.runModal() == .alertFirstButtonReturn ? felt.stringValue : nil)
    }

    // <input type="file"> (»Sæt foto på« på siden og forsiden): WKWebView på Mac viser ingen
    // filvælger af sig selv — uden denne metode skete der ingenting (hoved-note #332, 2/1-2027).
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.allowedContentTypes = [.image]
        panel.prompt = "Vælg"
        panel.message = "Vælg billede til bogen"
        let svar: (NSApplication.ModalResponse) -> Void = { completionHandler($0 == .OK ? panel.urls : nil) }
        if let vindue = webView.window { panel.beginSheetModal(for: vindue, completionHandler: svar) }
        else { svar(panel.runModal()) }
    }

    @objc func genindlaes(_ sender: Any?) { webView.reloadFromOrigin() }   /* v65: udenom cachen — Pages siger max-age=600, så reload() viste op til 10 min gammel bog */
}

// Menulinje — nødvendig for Cmd+Q, Cmd+C/V/X, Cmd+W og Cmd+R
func bygMenu(delegate: AppDelegate) {
    let hovedmenu = NSMenu()

    let appPunkt = NSMenuItem()
    hovedmenu.addItem(appPunkt)
    let appMenu = NSMenu()
    appPunkt.submenu = appMenu
    appMenu.addItem(withTitle: "Skjul Paperhead", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
    appMenu.addItem(NSMenuItem.separator())
    appMenu.addItem(withTitle: "Slut Paperhead", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

    let redigerPunkt = NSMenuItem()
    hovedmenu.addItem(redigerPunkt)
    let redigerMenu = NSMenu(title: "Rediger")
    redigerPunkt.submenu = redigerMenu
    redigerMenu.addItem(withTitle: "Fortryd", action: Selector(("undo:")), keyEquivalent: "z")
    redigerMenu.addItem(withTitle: "Gentag", action: Selector(("redo:")), keyEquivalent: "Z")
    redigerMenu.addItem(NSMenuItem.separator())
    redigerMenu.addItem(withTitle: "Klip", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
    redigerMenu.addItem(withTitle: "Kopier", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
    redigerMenu.addItem(withTitle: "Sæt ind", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
    redigerMenu.addItem(withTitle: "Vælg alt", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

    let visPunkt = NSMenuItem()
    hovedmenu.addItem(visPunkt)
    let visMenu = NSMenu(title: "Vis")
    visPunkt.submenu = visMenu
    let genindlaes = NSMenuItem(title: "Genindlæs bogen", action: #selector(AppDelegate.genindlaes(_:)), keyEquivalent: "r")
    genindlaes.target = delegate
    visMenu.addItem(genindlaes)

    let vinduePunkt = NSMenuItem()
    hovedmenu.addItem(vinduePunkt)
    let vindueMenu = NSMenu(title: "Vindue")
    vinduePunkt.submenu = vindueMenu
    vindueMenu.addItem(withTitle: "Luk", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
    vindueMenu.addItem(withTitle: "Minimer", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")

    NSApp.mainMenu = hovedmenu
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
bygMenu(delegate: delegate)
app.run()
