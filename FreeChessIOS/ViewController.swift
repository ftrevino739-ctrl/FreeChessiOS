import UIKit
import WebKit

final class ViewController: UIViewController {

    // MARK: - UI

    private lazy var webView: WKWebView = {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // Enable JS injection from the start
        let userContent = config.userContentController
        userContent.add(self, name: "modMenuBridge")

        // Early script that runs on every page load (you can expand this later)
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

    private lazy var menuButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setTitle("\u{2630}", for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 22, weight: .bold)
        btn.backgroundColor = UIColor.black.withAlphaComponent(0.75)
        btn.setTitleColor(.white, for: .normal)
        btn.layer.cornerRadius = 22
        btn.layer.borderWidth = 1
        btn.layer.borderColor = UIColor.white.withAlphaComponent(0.3).cgColor
        btn.addTarget(self, action: #selector(toggleMenu), for: .touchUpInside)
        return btn
    }()

    private lazy var menuPanel: UIView = {
        let v = UIView()
        v.backgroundColor = UIColor(white: 0.08, alpha: 0.95)
        v.layer.cornerRadius = 14
        v.layer.borderWidth = 1
        v.layer.borderColor = UIColor.white.withAlphaComponent(0.15).cgColor
        v.isHidden = true
        v.alpha = 0
        return v
    }()

    private lazy var statusLabel: UILabel = {
        let l = UILabel()
        l.text = "FreeChess \u{2022} WebView"
        l.textColor = .lightGray
        l.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        l.textAlignment = .center
        return l
    }()

    // MARK: - State

    private var menuVisible = false
    private var menuButtons: [UIButton] = []

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupUI()
        loadChessSite()
    }

    override var prefersStatusBarHidden: Bool { true }
    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }

    // MARK: - Setup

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

            menuButton.widthAnchor.constraint(equalToConstant: 44),
            menuButton.heightAnchor.constraint(equalToConstant: 44),
            menuButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            menuButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),

            menuPanel.widthAnchor.constraint(equalToConstant: 220),
            menuPanel.trailingAnchor.constraint(equalTo: menuButton.trailingAnchor),
            menuPanel.bottomAnchor.constraint(equalTo: menuButton.topAnchor, constant: -12),
        ])

        buildMenuContent()
    }

    private func buildMenuContent() {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.alignment = .fill
        stack.translatesAutoresizingMaskIntoConstraints = false
        menuPanel.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: menuPanel.topAnchor, constant: 14),
            stack.leadingAnchor.constraint(equalTo: menuPanel.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: menuPanel.trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: menuPanel.bottomAnchor, constant: -14),
        ])

        // Title
        let title = UILabel()
        title.text = "MOD MENU"
        title.textColor = .white
        title.font = .systemFont(ofSize: 13, weight: .bold)
        title.textAlignment = .center
        stack.addArrangedSubview(title)

        stack.addArrangedSubview(makeSeparator())

        // Buttons – these are the entry points for features
        let actions: [(String, Selector)] = [
            ("Reload Page", #selector(actionReload)),
            ("Inject Console Hook", #selector(actionInjectConsole)),
            ("Hide Ads (JS)", #selector(actionHideAds)),
            ("Fullscreen Board", #selector(actionFullscreenBoard)),
            ("Eval Placeholder", #selector(actionEvalPlaceholder)),
            ("Clear Injected JS", #selector(actionClearJS)),
        ]

        for (title, sel) in actions {
            let btn = makeMenuButton(title: title, action: sel)
            menuButtons.append(btn)
            stack.addArrangedSubview(btn)
        }

        stack.addArrangedSubview(makeSeparator())
        stack.addArrangedSubview(statusLabel)
    }

    private func makeMenuButton(title: String, action: Selector) -> UIButton {
        let btn = UIButton(type: .system)
        btn.setTitle(title, for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = .systemFont(ofSize: 14, weight: .medium)
        btn.backgroundColor = UIColor.white.withAlphaComponent(0.08)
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

    // MARK: - Actions

    @objc private func toggleMenu() {
        menuVisible.toggle()
        if menuVisible {
            menuPanel.isHidden = false
            UIView.animate(withDuration: 0.22) {
                self.menuPanel.alpha = 1
                self.menuPanel.transform = .identity
            }
        } else {
            UIView.animate(withDuration: 0.18, animations: {
                self.menuPanel.alpha = 0
            }) { _ in
                self.menuPanel.isHidden = true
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
        // Generic ad-hiding attempt. Selectors will change; treat as starting point only.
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

    @objc private func actionFullscreenBoard() {
        // Attempts to enlarge the main board container. Needs live DOM inspection to be accurate.
        let js = """
        (function() {
            // Common board wrappers – verify on current chess.com build
            const candidates = [
                document.querySelector('chess-board'),
                document.querySelector('[class*="board"]'),
                document.querySelector('#board-layout-main')
            ].filter(Boolean);
            if (candidates.length === 0) return "board not found";
            const board = candidates[0];
            board.style.width = "100vw";
            board.style.height = "100vw";
            board.style.maxWidth = "100%";
            board.style.margin = "0 auto";
            return "board styled";
        })();
        """
        evaluate(js) { result in
            self.setStatus("\(result ?? "done")")
        }
    }

    @objc private func actionEvalPlaceholder() {
        // Placeholder for future engine / evaluation injection.
        // Real implementation would either:
        // 1. Run Stockfish WASM inside the page, or
        // 2. Bridge to a native engine and push results back via JS.
        let js = """
        (function() {
            window.__freeChess = window.__freeChess || {};
            window.__freeChess.lastEval = "eval not implemented – add engine here";
            return window.__freeChess.lastEval;
        })();
        """
        evaluate(js) { result in
            self.setStatus("\(result ?? "placeholder")")
        }
    }

    @objc private func actionClearJS() {
        // Soft reset – reload is the reliable way to clear injected state
        webView.reload()
        setStatus("Cleared via reload")
    }

    // MARK: - Helpers

    private func loadChessSite() {
        guard let url = URL(string: "https://www.chess.com") else { return }
        let request = URLRequest(url: url)
        webView.load(request)
        setStatus("Loading chess.com\u{2026}")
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

// MARK: - WKNavigationDelegate / WKUIDelegate / WKScriptMessageHandler

extension ViewController: WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        setStatus("Page loaded")
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        // Keep navigation inside the app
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
            setStatus(String(data.prefix(40)))
        }
    }
}
