import UIKit
import WebKit

/// FreeChessiOS WebView wrapper. Executor-style menu.
/// NOT native Chess.com injection. Stockfish/board arrows/AutoPlay moves need Theos tweak.
final class ViewController: UIViewController {

    private let accent = UIColor(red: 0.49, green: 0.66, blue: 0.32, alpha: 1.0)
    private let panelBg = UIColor(red: 0.10, green: 0.10, blue: 0.11, alpha: 0.98)
    private let rowBg = UIColor(white: 0.14, alpha: 1.0)

    private lazy var webView: WKWebView = {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        let uc = config.userContentController
        uc.add(self, name: "modMenuBridge")
        uc.addUserScript(WKUserScript(source: "window.__freeChess=window.__freeChess||{};window.__freeChess.adsHidden=false;true;", injectionTime: .atDocumentStart, forMainFrameOnly: false))
        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = self
        wv.uiDelegate = self
        wv.allowsBackForwardNavigationGestures = true
        wv.scrollView.contentInsetAdjustmentBehavior = .never
        return wv
    }()

    private lazy var menuButton: UIButton = {
        let btn = UIButton(type: .custom)
        btn.backgroundColor = UIColor.black.withAlphaComponent(0.85)
        btn.layer.cornerRadius = 26
        btn.layer.borderWidth = 1.5
        btn.layer.borderColor = accent.cgColor
        btn.clipsToBounds = true
        btn.addTarget(self, action: #selector(toggleMenu), for: .touchUpInside)
        btn.setImage(Self.makeLogoImage(size: 52), for: .normal)
        btn.imageView?.contentMode = .scaleAspectFit
        btn.contentEdgeInsets = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        return btn
    }()

    private static func makeLogoImage(size: CGFloat) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return renderer.image { ctx in
            let c = ctx.cgContext
            let rect = CGRect(x: 2, y: 2, width: size - 4, height: size - 4)
            c.setFillColor(UIColor(red: 0.49, green: 0.66, blue: 0.32, alpha: 1).cgColor)
            c.fillEllipse(in: rect)
            c.setFillColor(UIColor.white.cgColor)
            let cx = size / 2
            let path = UIBezierPath()
            path.move(to: CGPoint(x: cx - 10, y: size * 0.72))
            path.addLine(to: CGPoint(x: cx + 10, y: size * 0.72))
            path.addLine(to: CGPoint(x: cx + 7, y: size * 0.62))
            path.addLine(to: CGPoint(x: cx - 7, y: size * 0.62))
            path.close()
            path.move(to: CGPoint(x: cx - 5, y: size * 0.62))
            path.addLine(to: CGPoint(x: cx + 5, y: size * 0.62))
            path.addLine(to: CGPoint(x: cx + 4, y: size * 0.40))
            path.addLine(to: CGPoint(x: cx - 4, y: size * 0.40))
            path.close()
            path.move(to: CGPoint(x: cx - 6, y: size * 0.40))
            path.addLine(to: CGPoint(x: cx + 6, y: size * 0.40))
            path.addLine(to: CGPoint(x: cx + 3, y: size * 0.28))
            path.addLine(to: CGPoint(x: cx - 1, y: size * 0.32))
            path.addLine(to: CGPoint(x: cx - 3, y: size * 0.26))
            path.close()
            path.fill()
        }
    }

    private lazy var menuPanel: UIView = {
        let v = UIView()
        v.backgroundColor = panelBg
        v.layer.cornerRadius = 14
        v.layer.borderWidth = 1
        v.layer.borderColor = UIColor.white.withAlphaComponent(0.10).cgColor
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
        s.spacing = 8
        s.alignment = .fill
        return s
    }()

    private lazy var statusLabel: UILabel = {
        let l = UILabel()
        l.text = "WebView mode"
        l.textColor = UIColor.white.withAlphaComponent(0.45)
        l.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        l.textAlignment = .center
        l.numberOfLines = 2
        return l
    }()

    private var menuVisible = false
    private var assistantEnabled = true
    private var elo: Float = 1200
    private var useMaia = false
    private var autoPlay = false
    private var autoPlayDelay: Float = 0.8
    private var arrowCount: Int = 1
    private var showWinPct = false
    private var showEvalBar = true
    private var trackQuality = true
    private var adsHidden = false

    private var eloValueLabel: UILabel!
    private var delayValueLabel: UILabel!
    private var arrowValueLabel: UILabel!
    private var adsSwitch: UISwitch!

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
            menuPanel.widthAnchor.constraint(equalToConstant: 300),
            menuPanel.trailingAnchor.constraint(equalTo: menuButton.trailingAnchor),
            menuPanel.bottomAnchor.constraint(equalTo: menuButton.topAnchor, constant: -12),
            menuPanel.heightAnchor.constraint(lessThanOrEqualTo: view.heightAnchor, multiplier: 0.75),
        ])
        buildPanel()
    }

    private func buildPanel() {
        menuPanel.addSubview(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: menuPanel.topAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: menuPanel.leadingAnchor, constant: 10),
            scrollView.trailingAnchor.constraint(equalTo: menuPanel.trailingAnchor, constant: -10),
            scrollView.bottomAnchor.constraint(equalTo: menuPanel.bottomAnchor, constant: -10),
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

        let header = UILabel()
        header.text = "FREECHESS"
        header.textColor = accent
        header.font = .systemFont(ofSize: 15, weight: .bold)
        header.textAlignment = .center
        contentStack.addArrangedSubview(header)

        let sub = UILabel()
        sub.text = "WebView overlay"
        sub.textColor = UIColor.white.withAlphaComponent(0.4)
        sub.font = .systemFont(ofSize: 10, weight: .medium)
        sub.textAlignment = .center
        contentStack.addArrangedSubview(sub)

        contentStack.addArrangedSubview(sectionHeader("ASSISTANT MODIFICATIONS"))
        contentStack.addArrangedSubview(switchRow(title: "Enabled", isOn: assistantEnabled, action: #selector(onEnabled)))

        eloValueLabel = valueLabel("ELO \(Int(elo))")
        contentStack.addArrangedSubview(eloValueLabel)
        let eloSlider = UISlider()
        eloSlider.minimumValue = 400
        eloSlider.maximumValue = 3500
        eloSlider.value = elo
        eloSlider.minimumTrackTintColor = accent
        eloSlider.addTarget(self, action: #selector(onElo(_:)), for: .valueChanged)
        contentStack.addArrangedSubview(padded(eloSlider))

        contentStack.addArrangedSubview(switchRow(title: "Maia (human-like)", isOn: useMaia, action: #selector(onMaia)))
        contentStack.addArrangedSubview(switchRow(title: "Auto Play", isOn: autoPlay, action: #selector(onAutoPlay)))

        delayValueLabel = valueLabel(String(format: "Delay %.1fs", autoPlayDelay))
        contentStack.addArrangedSubview(delayValueLabel)
        let delaySlider = UISlider()
        delaySlider.minimumValue = 0
        delaySlider.maximumValue = 5
        delaySlider.value = autoPlayDelay
        delaySlider.minimumTrackTintColor = accent
        delaySlider.addTarget(self, action: #selector(onDelay(_:)), for: .valueChanged)
        contentStack.addArrangedSubview(padded(delaySlider))

        arrowValueLabel = valueLabel("Arrows: \(arrowCount)")
        contentStack.addArrangedSubview(arrowValueLabel)
        let step = UIStepper()
        step.minimumValue = 1
        step.maximumValue = 3
        step.value = Double(arrowCount)
        step.addTarget(self, action: #selector(onArrows(_:)), for: .valueChanged)
        contentStack.addArrangedSubview(padded(step))

        contentStack.addArrangedSubview(switchRow(title: "Show Win %", isOn: showWinPct, action: #selector(onWinPct)))
        contentStack.addArrangedSubview(switchRow(title: "Eval Bar", isOn: showEvalBar, action: #selector(onEvalBar)))
        contentStack.addArrangedSubview(switchRow(title: "Move Analysis", isOn: trackQuality, action: #selector(onQuality)))

        let limitNote = UILabel()
        limitNote.text = "Board arrows, engine moves and Auto Play only work in the native Chess.com tweak. Here they store settings only."
        limitNote.textColor = UIColor.orange.withAlphaComponent(0.75)
        limitNote.font = .systemFont(ofSize: 9)
        limitNote.numberOfLines = 0
        contentStack.addArrangedSubview(limitNote)

        contentStack.addArrangedSubview(sectionHeader("ENVIRONMENT"))
        adsSwitch = UISwitch()
        adsSwitch.isOn = adsHidden
        adsSwitch.onTintColor = accent
        adsSwitch.addTarget(self, action: #selector(onAdsToggle), for: .valueChanged)
        contentStack.addArrangedSubview(switchRow(title: "Hide Ads", control: adsSwitch))

        contentStack.addArrangedSubview(separator())
        contentStack.addArrangedSubview(statusLabel)
    }

    private func sectionHeader(_ text: String) -> UIView {
        let wrap = UIView()
        let l = UILabel()
        l.text = text
        l.textColor = accent
        l.font = .systemFont(ofSize: 11, weight: .bold)
        l.translatesAutoresizingMaskIntoConstraints = false
        wrap.addSubview(l)
        NSLayoutConstraint.activate([
            l.topAnchor.constraint(equalTo: wrap.topAnchor, constant: 10),
            l.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 4),
            l.trailingAnchor.constraint(equalTo: wrap.trailingAnchor),
            l.bottomAnchor.constraint(equalTo: wrap.bottomAnchor, constant: -2),
        ])
        return wrap
    }

    private func switchRow(title: String, isOn: Bool, action: Selector) -> UIView {
        let sw = UISwitch()
        sw.isOn = isOn
        sw.onTintColor = accent
        sw.addTarget(self, action: action, for: .valueChanged)
        return switchRow(title: title, control: sw)
    }

    private func switchRow(title: String, control: UIView) -> UIView {
        let row = UIView()
        row.backgroundColor = rowBg
        row.layer.cornerRadius = 8
        let label = UILabel()
        label.text = title
        label.textColor = .white
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.translatesAutoresizingMaskIntoConstraints = false
        control.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(label)
        row.addSubview(control)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: 42),
            label.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12),
            label.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            control.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12),
            control.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }

    private func valueLabel(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.textColor = UIColor.white.withAlphaComponent(0.85)
        l.font = .monospacedSystemFont(ofSize: 12, weight: .medium)
        return l
    }

    private func padded(_ v: UIView) -> UIView {
        let w = UIView()
        v.translatesAutoresizingMaskIntoConstraints = false
        w.addSubview(v)
        NSLayoutConstraint.activate([
            v.topAnchor.constraint(equalTo: w.topAnchor, constant: 2),
            v.leadingAnchor.constraint(equalTo: w.leadingAnchor, constant: 4),
            v.trailingAnchor.constraint(equalTo: w.trailingAnchor, constant: -4),
            v.bottomAnchor.constraint(equalTo: w.bottomAnchor, constant: -2),
        ])
        return w
    }

    private func separator() -> UIView {
        let v = UIView()
        v.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        v.heightAnchor.constraint(equalToConstant: 1).isActive = true
        return v
    }

    @objc private func toggleMenu() {
        menuVisible.toggle()
        if menuVisible {
            menuPanel.isHidden = false
            UIView.animate(withDuration: 0.2) { self.menuPanel.alpha = 1 }
        } else {
            UIView.animate(withDuration: 0.15, animations: { self.menuPanel.alpha = 0 }) { _ in
                self.menuPanel.isHidden = true
            }
        }
    }

    @objc private func onEnabled(_ s: UISwitch) {
        assistantEnabled = s.isOn
        setStatus(assistantEnabled ? "Assistant enabled (settings only)" : "Assistant disabled")
    }

    @objc private func onElo(_ s: UISlider) {
        elo = s.value
        eloValueLabel.text = "ELO \(Int(elo))"
    }

    @objc private func onMaia(_ s: UISwitch) {
        useMaia = s.isOn
        setStatus(useMaia ? "Maia preference ON" : "Maia preference OFF")
    }

    @objc private func onAutoPlay(_ s: UISwitch) {
        autoPlay = s.isOn
        setStatus(autoPlay ? "Auto Play preference ON - cannot move pieces in WebView" : "Auto Play OFF")
    }

    @objc private func onDelay(_ s: UISlider) {
        autoPlayDelay = s.value
        delayValueLabel.text = String(format: "Delay %.1fs", autoPlayDelay)
    }

    @objc private func onArrows(_ s: UIStepper) {
        arrowCount = Int(s.value)
        arrowValueLabel.text = "Arrows: \(arrowCount)"
    }

    @objc private func onWinPct(_ s: UISwitch) { showWinPct = s.isOn }
    @objc private func onEvalBar(_ s: UISwitch) { showEvalBar = s.isOn }
    @objc private func onQuality(_ s: UISwitch) { trackQuality = s.isOn }

    @objc private func onAdsToggle() {
        adsHidden = adsSwitch.isOn
        applyHideAds(adsHidden)
    }

    private func applyHideAds(_ hide: Bool) {
        let js: String
        if hide {
            js = """
            (function(){
              if(window.__freeChessAdsStyle)return'already on';
              var style=document.createElement('style');
              style.id='freechess-hide-ads';
              style.textContent=[
                '[class*="ad-container"]{display:none!important}',
                '[class*="ad_container"]{display:none!important}',
                '[class*="adsbox"]{display:none!important}',
                '[id*="google_ads"]{display:none!important}',
                '[id*="div-gpt-ad"]{display:none!important}',
                'iframe[src*="googlesyndication"]{display:none!important}',
                'iframe[src*="doubleclick"]{display:none!important}',
                '[data-cy="ad"]{display:none!important}',
                '[class*="promo-banner"]{display:none!important}',
                '[class*="sponsorship"]{display:none!important}'
              ].join('');
              document.documentElement.appendChild(style);
              window.__freeChessAdsStyle=style;
              window.__freeChess.adsHidden=true;
              return'ads hidden';
            })();
            """
        } else {
            js = """
            (function(){
              var s=document.getElementById('freechess-hide-ads');
              if(s)s.remove();
              window.__freeChessAdsStyle=null;
              window.__freeChess.adsHidden=false;
              return'ads restored';
            })();
            """
        }
        evaluate(js) { _ in
            self.setStatus(hide ? "Hide Ads ON" : "Hide Ads OFF")
        }
    }

    private func loadChessSite() {
        guard let url = URL(string: "https://www.chess.com") else { return }
        webView.load(URLRequest(url: url))
        setStatus("Loading chess.com")
    }

    private func evaluate(_ js: String, completion: ((Any?) -> Void)? = nil) {
        webView.evaluateJavaScript(js) { result, error in
            if let error = error {
                self.setStatus("JS: \(error.localizedDescription)")
                completion?(nil)
                return
            }
            completion?(result)
        }
    }

    private func setStatus(_ text: String) {
        DispatchQueue.main.async { self.statusLabel.text = text }
    }
}

extension ViewController: WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        setStatus("Page loaded")
        if adsHidden { applyHideAds(true) }
    }
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(.allow)
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "modMenuBridge",
              let body = message.body as? [String: Any],
              let type = body["type"] as? String else { return }
        if type == "log" || type == "console" {
            let data = body["data"] as? String ?? ""
            setStatus(String(data.prefix(48)))
        }
    }
}
