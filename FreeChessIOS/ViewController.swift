import UIKit
import WebKit

final class ViewController: UIViewController, WKNavigationDelegate, WKScriptMessageHandler {
    private let green = UIColor(red: 0.49, green: 0.66, blue: 0.32, alpha: 1)

    private lazy var web: WKWebView = {
        let c = WKWebViewConfiguration()
        c.allowsInlineMediaPlayback = true
        c.userContentController.add(self, name: "fc")
        let w = WKWebView(frame: .zero, configuration: c)
        w.navigationDelegate = self
        w.scrollView.contentInsetAdjustmentBehavior = .never
        return w
    }()

    private let orb = UIButton(type: .custom)
    private var dragging = false
    private let dim = UIView()
    private let panel = UIView()
    private let stack = UIStackView()
    private let status = UILabel()
    private var open = false
    private var adsOn = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        web.frame = view.bounds
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(web)

        dim.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        dim.isHidden = true
        dim.alpha = 0
        dim.frame = view.bounds
        dim.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        dim.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(close)))
        view.addSubview(dim)

        panel.backgroundColor = UIColor(red: 0.08, green: 0.08, blue: 0.09, alpha: 0.97)
        panel.layer.cornerRadius = 20
        panel.clipsToBounds = true
        panel.isHidden = true
        panel.alpha = 0
        view.addSubview(panel)

        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("X", for: .normal)
        closeBtn.setTitleColor(.white, for: .normal)
        closeBtn.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
        closeBtn.backgroundColor = UIColor.white.withAlphaComponent(0.15)
        closeBtn.layer.cornerRadius = 18
        closeBtn.frame = CGRect(x: 0, y: 12, width: 36, height: 36)
        closeBtn.addTarget(self, action: #selector(close), for: .touchUpInside)
        panel.addSubview(closeBtn)

        let scroll = UIScrollView()
        panel.addSubview(scroll)
        stack.axis = .vertical
        stack.spacing = 10
        scroll.addSubview(stack)

        let logoView = UIImageView(image: Self.drawLogo(size: 72))
        logoView.contentMode = .scaleAspectFit
        logoView.translatesAutoresizingMaskIntoConstraints = false
        logoView.heightAnchor.constraint(equalToConstant: 72).isActive = true
        stack.addArrangedSubview(logoView)

        let title = UILabel()
        title.text = "FREECHESS 1.3"
        title.textColor = green
        title.font = .systemFont(ofSize: 22, weight: .bold)
        title.textAlignment = .center
        stack.addArrangedSubview(title)

        stack.addArrangedSubview(makeSwitch("Ocultar anuncios", false) { [weak self] on in
            self?.adsOn = on
            self?.toggleAds(on)
        })
        stack.addArrangedSubview(makeBtn("Recargar pagina") { [weak self] in self?.web.reload() })

        status.text = "FreeChess 1.3 — toca la orbe"
        status.textColor = UIColor.white.withAlphaComponent(0.5)
        status.font = .systemFont(ofSize: 12)
        status.textAlignment = .center
        status.numberOfLines = 2
        stack.addArrangedSubview(status)

        orb.frame = CGRect(x: 0, y: 0, width: 64, height: 64)
        orb.backgroundColor = .black
        orb.layer.cornerRadius = 32
        orb.clipsToBounds = true
        orb.layer.borderWidth = 2
        orb.layer.borderColor = green.cgColor
        orb.setImage(Self.drawLogo(size: 64), for: .normal)
        orb.imageView?.contentMode = .scaleAspectFill
        orb.adjustsImageWhenHighlighted = false
        orb.addTarget(self, action: #selector(orbTap), for: .touchUpInside)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(orbPan(_:)))
        pan.cancelsTouchesInView = false
        orb.addGestureRecognizer(pan)
        view.addSubview(orb)

        web.load(URLRequest(url: URL(string: "https://www.chess.com")!))
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        web.frame = view.bounds
        dim.frame = view.bounds
        let m: CGFloat = 16
        panel.frame = CGRect(x: m, y: view.safeAreaInsets.top + 8,
                             width: view.bounds.width - m * 2,
                             height: view.bounds.height - view.safeAreaInsets.top - view.safeAreaInsets.bottom - 16)
        if let closeBtn = panel.subviews.first(where: { $0 is UIButton }) {
            closeBtn.frame = CGRect(x: panel.bounds.width - 48, y: 12, width: 36, height: 36)
        }
        if let scroll = panel.subviews.first(where: { $0 is UIScrollView }) as? UIScrollView {
            scroll.frame = CGRect(x: 16, y: 56, width: panel.bounds.width - 32, height: panel.bounds.height - 72)
            stack.frame = CGRect(x: 0, y: 0, width: scroll.bounds.width, height: 420)
            scroll.contentSize = CGSize(width: scroll.bounds.width, height: 420)
        }
        if orb.center == .zero || !view.bounds.insetBy(dx: 20, dy: 20).contains(orb.center) {
            orb.center = CGPoint(x: view.bounds.width - 40, y: view.bounds.height - view.safeAreaInsets.bottom - 50)
        }
        view.bringSubviewToFront(dim)
        view.bringSubviewToFront(panel)
        view.bringSubviewToFront(orb)
    }

    override var prefersStatusBarHidden: Bool { true }

    @objc private func orbTap() {
        if dragging { dragging = false; return }
        if open { close() } else { openMenu() }
    }

    @objc private func orbPan(_ g: UIPanGestureRecognizer) {
        let p = g.location(in: view)
        switch g.state {
        case .changed:
            dragging = true
            let m: CGFloat = 30
            orb.center = CGPoint(
                x: min(max(m, p.x), view.bounds.width - m),
                y: min(max(m + view.safeAreaInsets.top, p.y), view.bounds.height - m - view.safeAreaInsets.bottom)
            )
        case .ended, .cancelled:
            let left: CGFloat = 40
            let right = view.bounds.width - 40
            let x = orb.center.x < view.bounds.width / 2 ? left : right
            UIView.animate(withDuration: 0.2) { self.orb.center.x = x }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { self.dragging = false }
        default: break
        }
    }

    private func openMenu() {
        open = true
        dim.isHidden = false
        panel.isHidden = false
        view.bringSubviewToFront(dim)
        view.bringSubviewToFront(panel)
        view.bringSubviewToFront(orb)
        UIView.animate(withDuration: 0.25) {
            self.dim.alpha = 1
            self.panel.alpha = 1
        }
    }

    @objc private func close() {
        open = false
        UIView.animate(withDuration: 0.2, animations: {
            self.dim.alpha = 0
            self.panel.alpha = 0
        }) { _ in
            self.dim.isHidden = true
            self.panel.isHidden = true
        }
    }

    private func makeSwitch(_ title: String, _ on: Bool, _ handler: @escaping (Bool) -> Void) -> UIView {
        let row = UIView()
        row.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        row.layer.cornerRadius = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: 50).isActive = true
        let lab = UILabel()
        lab.text = title
        lab.textColor = .white
        lab.font = .systemFont(ofSize: 16, weight: .semibold)
        let sw = UISwitch()
        sw.isOn = on
        sw.onTintColor = green
        sw.addAction(UIAction { _ in handler(sw.isOn) }, for: .valueChanged)
        lab.translatesAutoresizingMaskIntoConstraints = false
        sw.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(lab)
        row.addSubview(sw)
        NSLayoutConstraint.activate([
            lab.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            lab.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            sw.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            sw.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }

    private func makeBtn(_ title: String, _ handler: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        b.backgroundColor = green.withAlphaComponent(0.35)
        b.layer.cornerRadius = 12
        b.layer.borderWidth = 1
        b.layer.borderColor = green.cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 14, left: 12, bottom: 14, right: 12)
        b.addAction(UIAction { _ in handler() }, for: .touchUpInside)
        return b
    }

    private func toggleAds(_ on: Bool) {
        let js: String
        if on {
            js = "(function(){var s=document.getElementById('fc-ads');if(s)return;s=document.createElement('style');s.id='fc-ads';s.textContent='[class*=\"ad-container\"],[id*=\"google_ads\"],iframe[src*=\"doubleclick\"],iframe[src*=\"googlesyndication\"]{display:none!important}';document.documentElement.appendChild(s);})();"
        } else {
            js = "(function(){var s=document.getElementById('fc-ads');if(s)s.remove();})();"
        }
        web.evaluateJavaScript(js) { [weak self] _, _ in
            self?.status.text = on ? "Anuncios ocultos" : "Anuncios visibles"
        }
    }

    private static func drawLogo(size: CGFloat) -> UIImage {
        let r = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return r.image { ctx in
            let c = ctx.cgContext
            c.setFillColor(UIColor.black.cgColor)
            c.fill(CGRect(origin: .zero, size: CGSize(width: size, height: size)))
            let g = UIColor(red: 0.49, green: 0.66, blue: 0.32, alpha: 1).cgColor
            c.setStrokeColor(g)
            c.setLineWidth(max(2, size * 0.06))
            let cx = size / 2, cy = size * 0.42, rad = size * 0.32
            let hex = UIBezierPath()
            for i in 0..<6 {
                let a = CGFloat(i) * .pi / 3 - .pi / 2
                let p = CGPoint(x: cx + rad * cos(a), y: cy + rad * sin(a))
                if i == 0 { hex.move(to: p) } else { hex.addLine(to: p) }
            }
            hex.close()
            hex.stroke()
            c.setFillColor(g)
            let kx = cx
            let baseY = size * 0.78
            let body = UIBezierPath()
            body.move(to: CGPoint(x: kx - size*0.14, y: baseY))
            body.addLine(to: CGPoint(x: kx + size*0.14, y: baseY))
            body.addLine(to: CGPoint(x: kx + size*0.11, y: size*0.55))
            body.addLine(to: CGPoint(x: kx - size*0.11, y: size*0.55))
            body.close()
            body.fill()
            let mid = UIBezierPath(roundedRect: CGRect(x: kx - size*0.08, y: size*0.42, width: size*0.16, height: size*0.14), cornerRadius: 2)
            mid.fill()
            let crossV = UIBezierPath(rect: CGRect(x: kx - size*0.025, y: size*0.22, width: size*0.05, height: size*0.22))
            crossV.fill()
            let crossH = UIBezierPath(rect: CGRect(x: kx - size*0.09, y: size*0.28, width: size*0.18, height: size*0.045))
            crossH.fill()
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        status.text = "v1.3 listo — toca la orbe"
        if adsOn { toggleAds(true) }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {}
}
