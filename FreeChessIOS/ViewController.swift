import UIKit
import WebKit

/// FreeChessiOS — WebView wrapper with a mod menu styled after
/// epic0001/chess-assistant (floating button + full settings panel).
/// This is NOT a native injection into the official Chess.com binary.
/// Real board hooks / Auto Play / engine arrows require the Theos tweak approach.
final class ViewController: UIViewController {

    // MARK: - Accent (matches chess-assistant green)

    private let accent = UIColor(red: 0.49, green: 0.66, blue: 0.32, alpha: 1.0)

    // MARK: - WebView

    private lazy var webView: WKWebView = {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        let userContent = config.userContentController
        userContent.add(self, name: "modMenuBridge")

        let earlyJS = """
        window.__freeChess = window.__freeChess || {};
        window.__freeChess.log = function(msg) {
            window.webkit.messageHandlers.modMenuBridge.postMessage({type: "log", data: String(msg)});
        };
        true;
        """
        let script = WKUserScript(source: earlyJS, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        userContent.addUserScript(script)

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = self
        wv.uiDelegate = self
        wv.allowsBackForwardNavigationGestures = true
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        return wv
    }()

    // MARK: - Floating button

    private lazy var menuButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setTitle("♟", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 26, weight: .medium)
        btn.backgroundColor = UIColor.black.withAlphaComponent(0.82)
        btn.setTitleColor(accent, for: .normal)
        btn.layer.cornerRadius = 26
        btn.layer.borderWidth = 1.5
        btn.layer.borderColor = accent.withAlphaComponent(0.6).cgColor
        btn.addTarget(self, action: #selector(toggleMenu), for: .touchUpInside)

        let long = UILongPressGestureRecognizer(target: self, action: #selector(longPressMenu(_:)))
        long.minimumPressDuration = 0.45
        btn.addGestureRecognizer(long)
        return btn
    }()

    // MARK: - Panel

    private lazy var menuPanel: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor(white: 0.07, alpha: 0.97)
        v.layer.cornerRadius = 16
        v.layer.borderWidth = 1
        v.layer.borderColor = UIColor.white.withAlphaComponent(0.12).cgColor
        v.isHidden = true
        v.alpha = 0
        v.clipsToBounds = true
        return v
    }()

    private lazy var scrollView: UIScrollView = {
        let s = UIScrollView()
        s.showsVerticalScrollIndicator = true
        s.alwaysBounceVertical = true
        return s
    }()

    private lazy var contentStack: UIStackView = {
        let s = UIStackView()
        s.axis = .vertical
        s.spacing = 10
        s.alignment = .fill
        return s
    }()

    private lazy var statusLabel: UILabel = {
        let l = UILabel()
        l.text = "FreeChess • WebView mode"
        l.textColor = .lightGray
        l.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        l.textAlignment = .center
        l.numberOfLines = 2
        return l
    }()

    // MARK: - State

    private var menuVisible = false
    private var enabled = true
    private var elo: Float = 1200
    private var useMaia = false
    private var autoPlay = false
    private var autoPlayDelay: Float = 0.8
    private var arrowCount: Int = 1
    private var showWinPct = false
    private var showEvalBar = true
    private var trackQuality = true
    private var assistantPaused = false

    private var enabledSwitch: UISwitch!
    private var eloSlider: UISlider!
    private var eloValueLabel: UILabel!
    private var maiaSwitch: UISwitch!
    private var autoPlaySwitch: UISwitch!
    private var delaySlider: UISlider!
    private var delayValueLabel: UILabel!
    private var arrowStepper: UIStepper!
    private var arrowValueLabel: UILabel!
    private var winPctSwitch: UISwitch!
    private var evalBarSwitch: UISwitch!
    private var qualitySwitch: UISwitch!
    private var pausedLabel: UILabel!

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupUI()
        loadChessSite()
    }

    override var prefersStatusBarHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }

    private func setupUI() {
        view.addSubview(webView)
        view.addSubview(menuPanel)
        view.addSubview(menuButton)

        webView.translatesAutoresizingMaskIntoConstraints = false
        menuButton.translatesAutoresizingMaskIntoConstraints = false
        menuPanel.translatesAutoresizingMaskIntoConstraints = false

        NSLayoutConstraint.activate([
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            menuButton.widthAnchor.constraint(equalToConstant: 52),
            menuButton.heightAnchor.constraint(equalToConstant: 52),
            menuButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            menuButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -20),

            menuPanel.widthAnchor.constraint(equalToConstant: 280),
            menuPanel.trailingAnchor.constraint(equalTo: menuButton.trailingAnchor),
            menuPanel.bottomAnchor.constraint(equalTo: menuButton.topAnchor, constant: -12),
            menuPanel.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.72),
        ])

        buildPanelContent()
    }

    private func buildPanelContent() {
        menuPanel.addSubview(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: menuPanel.topAnchor, constant: 12),
            scrollView.leadingAnchor.constraint(equalTo: menuPanel.leadingAnchor, constant: 12),
            scrollView.trailingAnchor.constraint(equalTo: menuPanel.trailingAnchor, constant: -12),
            scrollView.bottomAnchor.constraint(equalTo: menuPanel.bottomAnchor, constant: -12),
        ])

        scrollView.addSubview(contentStack)
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            contentStack.topAnchor.constraint(equalTo: scrollView.topAnchor),
            contentStack.leadingAnchor.constraint(equalTo: scrollView.leadingAnchor),
            contentStack.trailingAnchor.constraint(equalTo: scrollView.trailingAnchor),
            contentStack.bottomAnchor.constraint(equalTo: scrollView.bottomAnchor),
            contentStack.widthAnchor.constraint(equalTo: scrollView.widthAnchor),
        ])

        let title = UILabel()
        title.text = "CHESS ASSISTANT"
        title.textColor = accent
        title.font = .systemFont(ofSize: 14, weight: .bold)
        title.textAlignment = .center
        contentStack.addArrangedSubview(title)

        pausedLabel = UILabel()
        pausedLabel.text = ""
        pausedLabel.textColor = .systemOrange
        pausedLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        pausedLabel.textAlignment = .center
        contentStack.addArrangedSubview(pausedLabel)

        contentStack.addArrangedSubview(makeSeparator())

        enabledSwitch = UISwitch()
        enabledSwitch.isOn = enabled
        enabledSwitch.onTintColor = accent
        enabledSwitch.addTarget(self, action: #selector(onEnabledChanged), for: .valueChanged)
        contentStack.addArrangedSubview(makeRow(title: "Enabled", control: enabledSwitch))

        eloValueLabel = UILabel()
        eloValueLabel.textColor = .white
        eloValueLabel.font = .monospacedSystemFont(ofSize: 13, weight: .medium)
        eloValueLabel.text = "ELO \(Int(elo))"
        contentStack.addArrangedSubview(eloValueLabel)

        eloSlider = UISlider()
        eloSlider.minimumValue = 400
        eloSlider.maximumValue = 3500
        eloSlider.value = elo
        eloSlider.minimumTrackTintColor = accent
        eloSlider.addTarget(self, action: #selector(onEloChanged), for: .valueChanged)
        contentStack.addArrangedSubview(eloSlider)

        contentStack.addArrangedSubview(makeSeparator())

        maiaSwitch = UISwitch()
        maiaSwitch.isOn = useMaia
        maiaSwitch.onTintColor = accent
        maiaSwitch.addTarget(self, action: #selector(onMaiaChanged), for: .valueChanged)
        contentStack.addArrangedSubview(makeRow(title: "Maia (human-like)", control: maiaSwitch))

        autoPlaySwitch = UISwitch()
        autoPlaySwitch.isOn = autoPlay
        autoPlaySwitch.onTintColor = accent
        autoPlaySwitch.addTarget(self, action: #selector(onAutoPlayChanged), for: .valueChanged)
        contentStack.addArrangedSubview(makeRow(title: "Auto Play", control: autoPlaySwitch))

        delayValueLabel = UILabel()
        delayValueLabel.textColor = .lightGray
        delayValueLabel.font = .systemFont(ofSize: 12)
        delayValueLabel.text = "Delay \(String(format: \"%.1f\", autoPlayDelay))s"
        contentStack.addArrangedSubview(delayValueLabel)

        delaySlider = UISlider()
        delaySlider.minimumValue = 0
        delaySlider.maximumValue = 5
        delaySlider.value = autoPlayDelay
        delaySlider.minimumTrackTintColor = accent
        delaySlider.addTarget(self, action: #selector(onDelayChanged), for: .valueChanged)
        contentStack.addArrangedSubview(delaySlider)

        contentStack.addArrangedSubview(makeSeparator())

        arrowValueLabel = UILabel()
        arrowValueLabel.textColor = .white
        arrowValueLabel.font = .systemFont(ofSize: 13)
        arrowValueLabel.text = "Arrows: \(arrowCount)"
        contentStack.addArrangedSubview(arrowValueLabel)

        arrowStepper = UIStepper()
        arrowStepper.minimumValue = 1
        arrowStepper.maximumValue = 3
        arrowStepper.value = Double(arrowCount)
        arrowStepper.addTarget(self, action: #selector(onArrowChanged), for: .valueChanged)
        contentStack.addArrangedSubview(arrowStepper)

        winPctSwitch = UISwitch()
        winPctSwitch.isOn = showWinPct
        winPctSwitch.onTintColor = accent
        winPctSwitch.addTarget(self, action: #selector(onWinPctChanged), for: .valueChanged)
        contentStack.addArrangedSubview(makeRow(title: "Show Win %", control: winPctSwitch))

        evalBarSwitch = UISwitch()
        evalBarSwitch.isOn = showEvalBar
        evalBarSwitch.onTintColor = accent
        evalBarSwitch.addTarget(self, action: #selector(onEvalBarChanged), for: .valueChanged)
        contentStack.addArrangedSubview(makeRow(title: "Eval Bar", control: evalBarSwitch))

        qualitySwitch = UISwitch()
        qualitySwitch.isOn = trackQuality
        qualitySwitch.onTintColor = accent
        qualitySwitch.addTarget(self, action: #selector(onQualityChanged), for: .valueChanged)
        contentStack.addArrangedSubview(makeRow(title: "Move Analysis", control: qualitySwitch))

        contentStack.addArrangedSubview(makeSeparator())

        contentStack.addArrangedSubview(makeActionButton(title: "⚡ Safe Preset", action: #selector(actionSafePreset)))
        contentStack.addArrangedSubview(makeActionButton(title: "Copy FEN (JS)", action: #selector(actionCopyFEN)))
        contentStack.addArrangedSubview(makeActionButton(title: "Reload Page", action: #selector(actionReload)))
        contentStack.addArrangedSubview(makeActionButton(title: "Inject Console Hook", action: #selector(actionInjectConsole)))
        contentStack.addArrangedSubview(makeActionButton(title: "Hide Ads (JS)", action: #selector(actionHideAds)))

        contentStack.addArrangedSubview(makeSeparator())
        contentStack.addArrangedSubview(statusLabel)

        let note = UILabel()
        note.text = "WebView mode — no native board hooks.\nReal arrows / AutoPlay need Theos tweak."
        note.textColor = UIColor.orange.withAlphaComponent(0.85)
        note.font = .systemFont(ofSize: 10)
        note.textAlignment = .center
        note.numberOfLines = 2
        contentStack.addArrangedSubview(note)
    }

    private func makeRow(title: String, control: UIView) -> UIView {
        let row = UIStackView()
        row.axis = .horizontal
        row.alignment = .center
        row.distribution = .equalSpacing
        row.spacing = 8
        let label = UILabel()
        label.text = title
        label.textColor = .white
        label.font = .systemFont(ofSize: 14, weight: .medium)
        row.addArrangedSubview(label)
        row.addArrangedSubview(control)
        return row
    }

    private func makeActionButton(title: String, action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        btn.backgroundColor = UIColor.white.withAlphaComponent(0.09)
        btn.layer.cornerRadius = 8
        btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        btn.addTarget(self, action: action, for: .touchUpInside)
        return btn
    }

    private func makeSeparator() -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor.white.withAlphaComponent(0.12)
        v.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return v
    }

    @objc private func toggleMenu() {
        menuVisible.toggle()
        if menuVisible {
            menuPanel.isHidden = false
            UIView.animate(withDuration: 0.22) { self.menuPanel.alpha = 1 }
        } else {
            UIView.animate(withDuration: 0.18, animations: { self.menuPanel.alpha = 0 }) { _ in
                self.menuPanel.isHidden = true
            }
        }
    }

    @objc private func longPressMenu(_ g: UILongPressGestureRecognizer) {
        guard g.state == .began else { return }
        assistantPaused.toggle()
        pausedLabel.text = assistantPaused ? "⏸ PAUSED (long-press to resume)" : ""
        setStatus(assistantPaused ? "Assistant paused" : "Assistant resumed")
        menuButton.alpha = assistantPaused ? 0.45 : 1.0
    }

    @objc private func onEnabledChanged() {
        enabled = enabledSwitch.isOn
        setStatus(enabled ? "Enabled" : "Disabled")
    }

    @objc private func onEloChanged() {
        elo = eloSlider.value
        eloValueLabel.text = "ELO \(Int(elo))"
    }

    @objc private func onMaiaChanged() {
        useMaia = maiaSwitch.isOn
        setStatus(useMaia ? "Maia ON (human-like)" : "Maia OFF (Stockfish style)")
    }

    @objc private func onAutoPlayChanged() {
        autoPlay = autoPlaySwitch.isOn
        setStatus(autoPlay ? "Auto Play ON — WebView cannot move pieces natively" : "Auto Play OFF")
    }

    @objc private func onDelayChanged() {
        autoPlayDelay = delaySlider.value
        delayValueLabel.text = "Delay \(String(format: \"%.1f\", autoPlayDelay))s"
    }

    @objc private func onArrowChanged() {
        arrowCount = Int(arrowStepper.value)
        arrowValueLabel.text = "Arrows: \(arrowCount)"
    }

    @objc private func onWinPctChanged() {
        showWinPct = winPctSwitch.isOn
        setStatus(showWinPct ? "Win % mode" : "Centipawn mode")
    }

    @objc private func onEvalBarChanged() {
        showEvalBar = evalBarSwitch.isOn
        setStatus(showEvalBar ? "Eval bar ON" : "Eval bar OFF")
    }

    @objc private func onQualityChanged() {
        trackQuality = qualitySwitch.isOn
        setStatus(trackQuality ? "Move Analysis ON" : "Move Analysis OFF")
    }

    @objc private func actionSafePreset() {
        elo = 1000
        eloSlider.value = 1000
        eloValueLabel.text = "ELO 1000"
        useMaia = true
        maiaSwitch.isOn = true
        autoPlay = false
        autoPlaySwitch.isOn = false
        setStatus("⚡ Safe preset applied (ELO 1000, Maia on, AutoPlay off)")
    }

    @objc private func actionCopyFEN() {
        let js = """
        (function() {
            if (window.chess && window.chess.getFEN) return window.chess.getFEN();
            if (window.game && window.game.getFEN) return window.game.getFEN();
            const meta = document.querySelector('[data-fen], [fen], .fen');
            if (meta) return meta.getAttribute('data-fen') || meta.getAttribute('fen') || meta.textContent;
            return "FEN not found — inspect page for selector";
        })();
        """
        evaluate(js) { result in
            if let fen = result as? String {
                UIPasteboard.general.string = fen
                self.setStatus("FEN copied: \(fen.prefix(30))…")
            } else {
                self.setStatus("FEN not found on page")
            }
        }
    }

    @objc private func actionReload() {
        webView.reload()
        setStatus("Reloaded")
    }

    @objc private func actionInjectConsole() {
        let js = """
        (function() {
            if (window.__freeChessConsoleHooked) return "already hooked";
            window.__freeChessConsoleHooked = true;
            const oldLog = console.log;
            console.log = function(...args) {
                window.webkit.messageHandlers.modMenuBridge.postMessage({
                    type: "console",
                    data: args.map(a => String(a)).join(" ")
                });
                oldLog.apply(console, args);
            };
            return "console hooked";
        })();
        """
        evaluate(js) { result in
            self.setStatus("Console: \(result ?? "?")")
        }
    }

    @objc private func actionHideAds() {
        let js = """
        (function() {
            const selectors = [
                '[class*="ad"]', '[id*="ad"]', '[class*="banner"]',
                '[class*="promo"]', '[data-cy*="ad"]'
            ];
            let removed = 0;
            selectors.forEach(sel => {
                document.querySelectorAll(sel).forEach(el => {
                    el.style.display = "none";
                    removed++;
                });
            });
            return "hid ~" + removed + " elements";
        })();
        """
        evaluate(js) { result in
            self.setStatus("\(result ?? "done")")
        }
    }

    private func loadChessSite() {
        guard let url = URL(string: "https://www.chess.com") else { return }
        webView.load(URLRequest(url: url))
        setStatus("Loading chess.com…")
    }

    private func evaluate(_ js: String, completion: ((Any?) -> Void)? = nil) {
        webView.evaluateJavaScript(js) { result, error in
            if let error = error {
                self.setStatus("JS error: \(error.localizedDescription)")
                completion?(nil)
                return
            }
            completion?(result)
        }
    }

    private func setStatus(_ text: String) {
        DispatchQueue.main.async {
            self.statusLabel.text = text
        }
    }
}

extension ViewController: WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        setStatus("Page loaded")
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(.allow)
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard message.name == "modMenuBridge",
              let body = message.body as? [String: Any],
              let type = body["type"] as? String else { return }

        if type == "log" || type == "console" {
            let data = body["data"] as? String ?? ""
            print("[FreeChess JS] \(data)")
            setStatus(String(data.prefix(48)))
        }
    }
}
