import UIKit
import WebKit
import WidgetKit

// Paperhead — iOS-appen: fuld skærm om bogen (hoved-bog.html) + Siri via App Intents
// (se PaperheadIntents.swift). Siden bruger selv viewport-fit=cover og env(safe-area-inset-*),
// så webviewet fylder HELE skærmen og siden håndterer safe-area.
// Broen (../paperhead-bro/PaperheadBro.swift) giver bogen window.paperhead.native(...) →
// Kalender og Påmindelser via EventKit; tilladelses-teksterne står i xcode/Info.plist.

// Til test af en lokal udgave af bogen (fx inden push): start `python3 -m http.server 8765` i ~/apps og kør
//   xcrun simctl launch <sim> dk.ditzel.paperhead -bog http://localhost:8765/hoved-bog.html
let bogURL = URL(string: UserDefaults.standard.string(forKey: "bog") ?? "") ?? URL(string: "https://tpixel.github.io/apps/hoved-bog.html")!
let bogBaggrund = UIColor(red: 0x0C / 255.0, green: 0x0C / 255.0, blue: 0x12 / 255.0, alpha: 1.0)

/// Sendes når en note er gemt uden om webviewet (Siri) — bogen genindlæses så den viser noten.
let noteGemtBesked = Notification.Name("PaperheadNoteGemt")

final class BogController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    var webView: WKWebView!
    let bro = PaperheadBro(platform: "ios")   // JS ↔ Swift: kalender, påmindelser …
    /// Fane fra et deep link (paperhead://fane/skriv) der venter på at bogen er indlæst.
    var ventendeFane: String?

    /// Åbner bogen på en fane. Kaldes fra widget/URL-skema; fanen huskes hvis siden ikke er klar endnu.
    func aabnFane(_ fane: String) {
        let sikker = fane.filter { $0.isLetter || $0.isNumber || $0 == "-" }
        guard !sikker.isEmpty else { return }
        if webView.isLoading { ventendeFane = sikker; return }
        webView.evaluateJavaScript(
            "try{document.getElementById('forside').classList.add('aaben');skiftSide('\(sikker)');if(typeof gfanerSynlighed==='function')gfanerSynlighed();}catch(e){}",
            completionHandler: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let f = ventendeFane { ventendeFane = nil; aabnFane(f) }
        WidgetCenter.shared.reloadAllTimelines()   // bogen er åbnet → widgeten kan have ændret sig
        bro.selvtest()                             // -brotest <kald> → kald broen og log svaret (se PaperheadBro.swift)
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .lightContent }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = bogBaggrund

        let opsaetning = WKWebViewConfiguration()
        opsaetning.websiteDataStore = .default() // localStorage m.m. persisterer
        opsaetning.allowsInlineMediaPlayback = true
        opsaetning.applicationNameForUserAgent = "HovedetiOS" // bogen viser "iOS-app" på omslaget

        // Adgangsnøglen (Noegle.swift, gitignoreret) lægges i localStorage første gang,
        // så bogen ikke spørger om den efter (gen)installation. Findes der allerede en, røres den ikke.
        if let json = try? JSONSerialization.data(withJSONObject: [apiNoegle]),
           let liste = String(data: json, encoding: .utf8) {
            let js = "try{if(!localStorage.getItem('kontaktNoegle'))localStorage.setItem('kontaktNoegle',\(liste)[0])}catch(e){}"
            opsaetning.userContentController.addUserScript(
                WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }

        bro.installer(paa: opsaetning) // definerer window.paperhead KUN her i appen

        webView = WKWebView(frame: view.bounds, configuration: opsaetning)
        bro.webView = webView
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = true
        webView.isOpaque = false
        webView.backgroundColor = bogBaggrund
        webView.scrollView.backgroundColor = bogBaggrund
        // Siden håndterer selv safe-area via env() — ingen automatisk indrykning
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        // Træk ned for at genindlæse bogen
        let genindlaeser = UIRefreshControl()
        genindlaeser.tintColor = .white
        genindlaeser.addTarget(self, action: #selector(genindlaes(_:)), for: .valueChanged)
        webView.scrollView.refreshControl = genindlaeser

        view.addSubview(webView)
        webView.load(URLRequest(url: bogURL))

        // Siri har gemt en note mens appen var åben → vis den med det samme
        NotificationCenter.default.addObserver(forName: noteGemtBesked, object: nil, queue: .main) { [weak self] _ in
            self?.webView.reload()
        }
    }

    @objc func genindlaes(_ sender: UIRefreshControl) {
        webView.reload()
        sender.endRefreshing()
    }

    // Hvis siden fejler (fx ingen net ved opstart) → prøv igen efter 2 sek.
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            webView.load(URLRequest(url: bogURL))
        }
    }

    // Links der peger ud af bogen åbnes i Safari
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if navigationAction.navigationType == .linkActivated,
           let url = navigationAction.request.url,
           url.host != bogURL.host {
            UIApplication.shared.open(url)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    // target="_blank" → Safari
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url { UIApplication.shared.open(url) }
        return nil
    }

    // JS alert/confirm/prompt (bogen bruger confirm ved sletning)
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let boks = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        boks.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(boks, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let boks = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        boks.addAction(UIAlertAction(title: "Annuller", style: .cancel) { _ in completionHandler(false) })
        boks.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(boks, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        let boks = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        boks.addTextField { $0.text = defaultText }
        boks.addAction(UIAlertAction(title: "Annuller", style: .cancel) { _ in completionHandler(nil) })
        boks.addAction(UIAlertAction(title: "OK", style: .default) { _ in
            completionHandler(boks.textFields?.first?.text)
        })
        present(boks, animated: true)
    }
}

final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let vindue = UIWindow(frame: UIScreen.main.bounds)
        vindue.backgroundColor = bogBaggrund
        vindue.overrideUserInterfaceStyle = .dark
        vindue.rootViewController = BogController()
        vindue.makeKeyAndVisible()
        window = vindue
        return true
    }

    // paperhead://fane/<navn> (fra widgeten) → bogen åbner på fanen
    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
        guard url.scheme == "paperhead", url.host == "fane",
              let bog = window?.rootViewController as? BogController else { return false }
        let fane = url.pathComponents.dropFirst().first ?? "skriv"
        bog.aabnFane(fane)
        return true
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        WidgetCenter.shared.reloadAllTimelines()   // nye noter skrevet i bogen → widgeten følger med
    }
}

UIApplicationMain(CommandLine.argc, CommandLine.unsafeArgv, nil, NSStringFromClass(AppDelegate.self))
