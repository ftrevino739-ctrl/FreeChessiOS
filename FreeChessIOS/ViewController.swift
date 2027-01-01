import UIKit
import WebKit

/// FreeChess 1.5 - full menu + free orb
final class ViewController: UIViewController, WKNavigationDelegate, WKScriptMessageHandler {
    private let green = UIColor(red: 0.49, green: 0.66, blue: 0.32, alpha: 1)
    private let rowBg = UIColor.white.withAlphaComponent(0.10)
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
    private var orbPlaced = false
    private var orbShape = 0
    private let dim = UIView()
    private let panel = UIView()
    private let stack = UIStackView()
    private let status = UILabel()
    private var open = false
    private var assistantOn = true
    private var useMaia = false
    private var elo: Float = 1400
    private var showWinPct = true
    private var arrowCount = 3
    private var arrowThick: Float = 0
    private var showEvalBar = true
    private var arrowOpacity: Float = 0.3
    private var moveAnalysis = true
    private var evalLabels = true
    private var colorByEval = true
    private var autoPlay = false
    private var delay: Float = 0.8
    private var jitterOn = false
    private var jitterRange: Float = 1.0
    private var secondBestOn = false
    private var secondBestPct: Float = 10
    private var adsOn = false
    private var eloLabel: UILabel!
    private var delayLabel: UILabel!
    private var jitterLabel: UILabel!
    private var secondLabel: UILabel!
    private var opacityLabel: UILabel!
    private var autoTimer: Timer?
    private var lastAutoFEN: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        web.frame = view.bounds
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(web)
        dim.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        dim.isHidden = true; dim.alpha = 0
        dim.frame = view.bounds
        dim.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        dim.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(close)))
        view.addSubview(dim)
        panel.backgroundColor = UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 0.97)
        panel.layer.cornerRadius = 20
        panel.clipsToBounds = true
        panel.isHidden = true; panel.alpha = 0
        view.addSubview(panel)
        let closeBtn = UIButton(type: .system)
        closeBtn.setTitle("X", for: .normal)
        closeBtn.setTitleColor(.white, for: .normal)
        closeBtn.titleLabel?.font = .systemFont(ofSize: 16, weight: .bold)
        closeBtn.backgroundColor = UIColor.white.withAlphaComponent(0.15)
        closeBtn.layer.cornerRadius = 18
        closeBtn.tag = 9001
        closeBtn.addTarget(self, action: #selector(close), for: .touchUpInside)
        panel.addSubview(closeBtn)
        let scroll = UIScrollView()
        panel.addSubview(scroll)
        stack.axis = .vertical
        stack.spacing = 10
        scroll.addSubview(stack)
        buildMenu()
        setupOrb()
        web.load(URLRequest(url: URL(string: "https://www.chess.com")!))
    }

    private func buildMenu() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let title = UILabel()
        title.text = "Chess Assistant"
        title.textColor = .white
        title.font = .systemFont(ofSize: 22, weight: .bold)
        title.textAlignment = .center
        stack.addArrangedSubview(title)
        let sub = UILabel()
        sub.text = "Active · Stockfish · FreeChess 1.5"
        sub.textColor = UIColor.white.withAlphaComponent(0.45)
        sub.font = .systemFont(ofSize: 12)
        sub.textAlignment = .center
        stack.addArrangedSubview(sub)

        stack.addArrangedSubview(section("ENGINE"))
        stack.addArrangedSubview(segRow("Engine", ["SF18", "MAIA"], selected: useMaia ? 1 : 0) { [weak self] i in self?.useMaia = (i == 1) })
        eloLabel = valueLab("Strength (ELO)  \(Int(elo))")
        stack.addArrangedSubview(eloLabel)
        stack.addArrangedSubview(slider(elo, 400, 3500) { [weak self] v in self?.elo = v; self?.eloLabel.text = "Strength (ELO)  \(Int(v))" })

        stack.addArrangedSubview(section("DISPLAY"))
        stack.addArrangedSubview(segRow("Evaluation", ["Centipawn", "Win %"], selected: showWinPct ? 1 : 0) { [weak self] i in self?.showWinPct = (i == 1) })
        stack.addArrangedSubview(segRow("Arrows", ["1", "2", "3"], selected: arrowCount - 1) { [weak self] i in self?.arrowCount = i + 1 })
        stack.addArrangedSubview(segRow("Thickness", ["Thin", "Med", "Thick"], selected: Int(arrowThick)) { [weak self] i in self?.arrowThick = Float(i) })
        stack.addArrangedSubview(sw("Eval Bar", showEvalBar) { [weak self] v in self?.showEvalBar = v })
        opacityLabel = valueLab("Opacity  \(Int(arrowOpacity * 100))%")
        stack.addArrangedSubview(opacityLabel)
        stack.addArrangedSubview(slider(arrowOpacity, 0.1, 1.0) { [weak self] v in self?.arrowOpacity = v; self?.opacityLabel.text = "Opacity  \(Int(v * 100))%" })

        stack.addArrangedSubview(section("FEATURES"))
        stack.addArrangedSubview(sw("Move Analysis", moveAnalysis) { [weak self] v in self?.moveAnalysis = v })
        stack.addArrangedSubview(sw("Eval Labels", evalLabels) { [weak self] v in self?.evalLabels = v })
        stack.addArrangedSubview(sw("Color by Eval", colorByEval) { [weak self] v in self?.colorByEval = v })

        stack.addArrangedSubview(section("AUTO PLAY"))
        stack.addArrangedSubview(sw("Auto Play", autoPlay) { [weak self] v in self?.autoPlay = v; if v { self?.startAuto() } else { self?.stopAuto() } })
        delayLabel = valueLab(String(format: "Move Delay  %.1fs", delay))
        stack.addArrangedSubview(delayLabel)
        stack.addArrangedSubview(slider(delay, 0.1, 5.0) { [weak self] v in self?.delay = v; self?.delayLabel.text = String(format: "Move Delay  %.1fs", v); if self?.autoPlay == true { self?.startAuto() } })
        stack.addArrangedSubview(sw("Jitter", jitterOn) { [weak self] v in self?.jitterOn = v })
        jitterLabel = valueLab(String(format: "Jitter Range  ±%.1fs", jitterRange))
        stack.addArrangedSubview(jitterLabel)
        stack.addArrangedSubview(slider(jitterRange, 0.2, 3.0) { [weak self] v in self?.jitterRange = v; self?.jitterLabel.text = String(format: "Jitter Range  ±%.1fs", v) })
        stack.addArrangedSubview(sw("2nd Move Chance", secondBestOn) { [weak self] v in self?.secondBestOn = v })
        secondLabel = valueLab("2nd Move %  \(Int(secondBestPct))%")
        stack.addArrangedSubview(secondLabel)
        stack.addArrangedSubview(slider(secondBestPct, 0, 40) { [weak self] v in self?.secondBestPct = v; self?.secondLabel.text = "2nd Move %  \(Int(v))%" })

        stack.addArrangedSubview(section("CONTROLS"))
        stack.addArrangedSubview(btn("Pause Assistant", color: UIColor(red: 0.9, green: 0.25, blue: 0.25, alpha: 1)) { [weak self] in
            self?.assistantOn.toggle(); self?.stopAuto(); self?.autoPlay = false
            self?.setStatus(self?.assistantOn == true ? "Assistant on" : "Assistant paused")
        })
        stack.addArrangedSubview(btn("Preferred Settings (Ban-Safe)", color: UIColor(red: 0.2, green: 0.35, blue: 0.2, alpha: 1)) { [weak self] in
            self?.useMaia = true; self?.elo = 1000; self?.autoPlay = false; self?.stopAuto()
            self?.delay = 1.2; self?.jitterOn = true; self?.secondBestOn = true; self?.secondBestPct = 15; self?.arrowCount = 1
            self?.setStatus("Ban-Safe applied"); self?.buildMenu(); self?.layoutMenu()
        })
        stack.addArrangedSubview(btn("Analyze board (arrows)") { [weak self] in self?.runAnalyze() })
        stack.addArrangedSubview(btn("Play best move") { [weak self] in self?.runPlayMove() })
        stack.addArrangedSubview(btn("Open Chess.com app") { [weak self] in self?.openChessApp() })
        stack.addArrangedSubview(btn("Copy FEN") { [weak self] in self?.copyFEN() })

        stack.addArrangedSubview(section("ENVIRONMENT"))
        stack.addArrangedSubview(segRow("Orb shape", ["Circle", "Squircle", "Triangle"], selected: orbShape) { [weak self] i in
            self?.orbShape = i; self?.applyOrbShape()
        })
        stack.addArrangedSubview(sw("Hide Ads", adsOn) { [weak self] v in self?.adsOn = v; self?.toggleAds(v) })
        stack.addArrangedSubview(btn("Reload page") { [weak self] in self?.web.reload() })

        status.text = "1.5 - orbe libre (sin snap) · flechas 1/2/3 · formas"
        status.textColor = UIColor.white.withAlphaComponent(0.5)
        status.font = .systemFont(ofSize: 12)
        status.textAlignment = .center
        status.numberOfLines = 4
        stack.addArrangedSubview(status)
    }

    private func setupOrb() {
        orb.frame = CGRect(x: 0, y: 0, width: 64, height: 64)
        orb.backgroundColor = .black
        orb.clipsToBounds = true
        orb.layer.borderWidth = 2.5
        orb.layer.borderColor = green.cgColor
        orb.setImage(UIImage(named: "Logo") ?? Self.drawLogo(size: 64), for: .normal)
        orb.imageView?.contentMode = .scaleAspectFill
        orb.addTarget(self, action: #selector(orbTap), for: .touchUpInside)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(orbPan(_:)))
        pan.cancelsTouchesInView = false
        orb.addGestureRecognizer(pan)
        applyOrbShape()
        view.addSubview(orb)
        DispatchQueue.global(qos: .utility).async { EngineBridge.start() }
    }

    private func applyOrbShape() {
        orb.layer.mask = nil
        switch orbShape {
        case 1: orb.layer.cornerRadius = 18
        case 2:
            orb.layer.cornerRadius = 0
            let path = UIBezierPath()
            path.move(to: CGPoint(x: 32, y: 4)); path.addLine(to: CGPoint(x: 60, y: 56)); path.addLine(to: CGPoint(x: 4, y: 56)); path.close()
            let mask = CAShapeLayer(); mask.path = path.cgPath; orb.layer.mask = mask
        default: orb.layer.cornerRadius = 32
        }
    }

    private func layoutMenu() {
        if let scroll = panel.subviews.first(where: { $0 is UIScrollView }) as? UIScrollView {
            scroll.frame = CGRect(x: 14, y: 52, width: panel.bounds.width - 28, height: panel.bounds.height - 66)
            let h = max(stack.systemLayoutSizeFitting(CGSize(width: scroll.bounds.width, height: 0)).height, 1400)
            stack.frame = CGRect(x: 0, y: 0, width: scroll.bounds.width, height: h)
            scroll.contentSize = CGSize(width: scroll.bounds.width, height: h)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        web.frame = view.bounds; dim.frame = view.bounds
        let m: CGFloat = 16
        panel.frame = CGRect(x: m, y: view.safeAreaInsets.top + 6, width: view.bounds.width - m * 2,
                             height: view.bounds.height - view.safeAreaInsets.top - view.safeAreaInsets.bottom - 12)
        if let b = panel.viewWithTag(9001) { b.frame = CGRect(x: panel.bounds.width - 48, y: 12, width: 36, height: 36) }
        layoutMenu()
        if !orbPlaced {
            orb.center = CGPoint(x: view.bounds.width - 40, y: view.bounds.height - view.safeAreaInsets.bottom - 50)
            orbPlaced = true
        } else {
            let m2: CGFloat = 28
            orb.center = CGPoint(x: min(max(m2, orb.center.x), view.bounds.width - m2),
                                 y: min(max(m2 + view.safeAreaInsets.top, orb.center.y), view.bounds.height - m2 - view.safeAreaInsets.bottom))
        }
        view.bringSubviewToFront(dim); view.bringSubviewToFront(panel); view.bringSubviewToFront(orb)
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
            let m: CGFloat = 28
            orb.center = CGPoint(x: min(max(m, p.x), view.bounds.width - m),
                                 y: min(max(m + view.safeAreaInsets.top, p.y), view.bounds.height - m - view.safeAreaInsets.bottom))
        case .ended, .cancelled:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.dragging = false }
        default: break
        }
    }
    private func openMenu() {
        open = true; dim.isHidden = false; panel.isHidden = false
        view.bringSubviewToFront(dim); view.bringSubviewToFront(panel); view.bringSubviewToFront(orb)
        UIView.animate(withDuration: 0.25) { self.dim.alpha = 1; self.panel.alpha = 1 }
    }
    @objc private func close() {
        open = false
        UIView.animate(withDuration: 0.2, animations: { self.dim.alpha = 0; self.panel.alpha = 0 }) { _ in
            self.dim.isHidden = true; self.panel.isHidden = true
        }
    }
    private func openChessApp() {
        for s in ["chess://", "https://www.chess.com"] {
            if let u = URL(string: s) { UIApplication.shared.open(u); setStatus("Opening \(s)"); return }
        }
    }
    private func extractFEN(completion: @escaping (String?) -> Void) {
        let js = "(function(){function pieceChar(cls){var m=cls.match(/\\b([wb])([prnbqk])\\b/i);if(!m)return null;var c=m[2].toLowerCase();return m[1].toLowerCase()==='w'?c.toUpperCase():c;}function squareOf(el){var ds=el.getAttribute('data-square');if(ds&&/^[a-h][1-8]$/.test(ds))return ds;var cl=el.className||'';var m=cl.match(/square-([a-h][1-8])/);if(m)return m[1];m=cl.match(/\\b([a-h][1-8])\\b/);return m?m[1]:null;}var board=document.querySelector('wc-chess-board')||document.querySelector('[class*=\"board\"]');if(!board)return JSON.stringify({ok:false});var root=board.shadowRoot||board;var pieces=root.querySelectorAll('[class*=\"piece\"], .piece');var map={};pieces.forEach(function(el){var sq=squareOf(el);var ch=pieceChar(el.className||'');if(sq&&ch)map[sq]=ch;});var ranks=[];for(var r=8;r>=1;r--){var row='',empty=0;for(var f=0;f<8;f++){var sq=String.fromCharCode(97+f)+r;if(map[sq]){if(empty){row+=empty;empty=0;}row+=map[sq];}else empty++;}if(empty)row+=empty;ranks.push(row);}return JSON.stringify({ok:true,fen:ranks.join('/')+' w - - 0 1'});})();"
        web.evaluateJavaScript(js) { result, err in
            guard err == nil, let s = result as? String, let data = s.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let ok = obj["ok"] as? Bool, ok, let fen = obj["fen"] as? String else { completion(nil); return }
            completion(fen)
        }
    }
    private func drawArrows(uciMoves: [String], completion: ((String) -> Void)? = nil) {
        let n = min(arrowCount, uciMoves.count)
        let movesJSON = (try? String(data: JSONSerialization.data(withJSONObject: Array(uciMoves.prefix(n))), encoding: .utf8)) ?? "[]"
        let thick: Double = arrowThick == 0 ? 0.14 : (arrowThick == 1 ? 0.20 : 0.28)
        let op = Double(arrowOpacity)
        let js = "(function(){var old=document.getElementById('fc-arrows');if(old)old.remove();var board=document.querySelector('wc-chess-board')||document.querySelector('[class*=\"board\"]');if(!board)return 'no-board';var rect=board.getBoundingClientRect();var size=Math.min(rect.width,rect.height);if(size<40)return 'tiny';var svg=document.createElementNS('http://www.w3.org/2000/svg','svg');svg.id='fc-arrows';svg.setAttribute('style','position:absolute;left:'+rect.left+'px;top:'+rect.top+'px;width:'+size+'px;height:'+size+'px;pointer-events:none;z-index:9999;');svg.setAttribute('viewBox','0 0 8 8');var moves=\(movesJSON);var thick=\(thick);var op=\(op);function sq(s){return{x:s.charCodeAt(0)-97+0.5,y:8-(s.charCodeAt(1)-48)+0.5};}moves.forEach(function(m,i){if(!m||m.length<4)return;var a=sq(m.slice(0,2)),b=sq(m.slice(2,4));var line=document.createElementNS('http://www.w3.org/2000/svg','line');line.setAttribute('x1',a.x);line.setAttribute('y1',a.y);line.setAttribute('x2',b.x);line.setAttribute('y2',b.y);line.setAttribute('stroke','#81a851');line.setAttribute('stroke-width',i===0?thick*1.3:thick);line.setAttribute('stroke-opacity',op);svg.appendChild(line);});document.documentElement.appendChild(svg);return 'ok';})();"
        web.evaluateJavaScript(js) { r, _ in completion?(r as? String ?? "?") }
    }
    private func runAnalyze() {
        guard assistantOn else { setStatus("Paused"); return }
        extractFEN { [weak self] fen in
            guard let self = self, let fen = fen else { self?.setStatus("No FEN"); return }
            EngineBridge.go(fen: fen, depth: self.useMaia ? 8 : 12, elo: Int(self.elo), multipv: self.arrowCount) { lines in
                let moves = lines.map { $0.move }
                guard !moves.isEmpty else { self.setStatus("Sin lineas"); return }
                self.drawArrows(uciMoves: moves) { _ in self.setStatus("→ \(moves[0])") }
            }
        }
    }
    private func runPlayMove() {
        guard assistantOn else { return }
        extractFEN { [weak self] fen in
            guard let self = self, let fen = fen else { return }
            if self.lastAutoFEN == fen { return }
            EngineBridge.go(fen: fen, depth: 12, elo: Int(self.elo), multipv: self.secondBestOn ? 2 : 1) { lines in
                var pick = lines.first?.move
                if self.secondBestOn, lines.count > 1, Int.random(in: 1...100) <= Int(self.secondBestPct) { pick = lines[1].move }
                guard let mv = pick, mv.count >= 4 else { return }
                self.lastAutoFEN = fen
                let from = String(mv.prefix(2)), to = String(mv.dropFirst(2).prefix(2))
                let js = "(function(){function clickSq(sq){var el=document.querySelector('[data-square=\"'+sq+'\"]')||document.querySelector('.square-'+sq);if(!el)return false;el.dispatchEvent(new MouseEvent('mousedown',{bubbles:true}));el.dispatchEvent(new MouseEvent('mouseup',{bubbles:true}));el.click();return true;}if(!clickSq('\(from)'))return 'x';setTimeout(function(){clickSq('\(to)');},150);return 'ok';})();"
                self.web.evaluateJavaScript(js) { _, _ in self.setStatus("Played \(mv)") }
            }
        }
    }
    private func startAuto() {
        stopAuto()
        autoTimer = Timer.scheduledTimer(withTimeInterval: max(0.8, TimeInterval(delay)), repeats: true) { [weak self] _ in
            guard let self = self, self.autoPlay, self.assistantOn else { return }
            var wait = TimeInterval(self.delay)
            if self.jitterOn { wait = max(0.4, wait + Double.random(in: -Double(self.jitterRange)...Double(self.jitterRange))) }
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { self.runPlayMove() }
        }
    }
    private func stopAuto() { autoTimer?.invalidate(); autoTimer = nil; lastAutoFEN = nil }
    private func copyFEN() {
        extractFEN { [weak self] fen in
            guard let fen = fen else { self?.setStatus("No FEN"); return }
            UIPasteboard.general.string = fen; self?.setStatus("FEN copied")
        }
    }
    private func toggleAds(_ on: Bool) {
        let js = on
            ? "(function(){var s=document.getElementById('fc-ads');if(s)return;s=document.createElement('style');s.id='fc-ads';s.textContent='[class*=\"ad-container\"],iframe[src*=\"doubleclick\"]{display:none!important}';document.head.appendChild(s);})();"
            : "(function(){var s=document.getElementById('fc-ads');if(s)s.remove();})();"
        web.evaluateJavaScript(js, completionHandler: nil)
    }
    private func setStatus(_ t: String) { DispatchQueue.main.async { self.status.text = t } }
    private func section(_ t: String) -> UILabel { let l = UILabel(); l.text = t; l.textColor = green; l.font = .systemFont(ofSize: 12, weight: .semibold); return l }
    private func valueLab(_ t: String) -> UILabel { let l = UILabel(); l.text = t; l.textColor = .white; l.font = .systemFont(ofSize: 14); return l }
    private func sw(_ title: String, _ on: Bool, _ change: @escaping (Bool) -> Void) -> UIView {
        let row = UIView(); row.backgroundColor = rowBg; row.layer.cornerRadius = 12
        row.translatesAutoresizingMaskIntoConstraints = false; row.heightAnchor.constraint(equalToConstant: 44).isActive = true
        let lab = UILabel(); lab.text = title; lab.textColor = .white; lab.font = .systemFont(ofSize: 15)
        let s = UISwitch(); s.isOn = on; s.onTintColor = green
        s.addAction(UIAction { a in change((a.sender as! UISwitch).isOn) }, for: .valueChanged)
        lab.translatesAutoresizingMaskIntoConstraints = false; s.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(lab); row.addSubview(s)
        NSLayoutConstraint.activate([
            lab.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 12), lab.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            s.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -12), s.centerYAnchor.constraint(equalTo: row.centerYAnchor)
        ])
        return row
    }
    private func slider(_ value: Float, _ minV: Float, _ maxV: Float, _ change: @escaping (Float) -> Void) -> UISlider {
        let s = UISlider(); s.minimumValue = minV; s.maximumValue = maxV; s.value = value; s.minimumTrackTintColor = green
        s.addAction(UIAction { a in change((a.sender as! UISlider).value) }, for: .valueChanged); return s
    }
    private func btn(_ title: String, color: UIColor? = nil, _ action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system); b.setTitle(title, for: .normal); b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        b.backgroundColor = color ?? green.withAlphaComponent(0.85); b.layer.cornerRadius = 12
        b.translatesAutoresizingMaskIntoConstraints = false; b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        b.addAction(UIAction { _ in action() }, for: .touchUpInside); return b
    }
    private func segRow(_ title: String, _ items: [String], selected: Int, _ change: @escaping (Int) -> Void) -> UIView {
        let wrap = UIView(); wrap.backgroundColor = rowBg; wrap.layer.cornerRadius = 12
        let lab = UILabel(); lab.text = title; lab.textColor = .white; lab.font = .systemFont(ofSize: 14)
        let seg = UISegmentedControl(items: items); seg.selectedSegmentIndex = min(max(0, selected), items.count - 1)
        seg.selectedSegmentTintColor = green
        seg.setTitleTextAttributes([.foregroundColor: UIColor.white], for: .normal)
        seg.setTitleTextAttributes([.foregroundColor: UIColor.black], for: .selected)
        seg.addAction(UIAction { a in change((a.sender as! UISegmentedControl).selectedSegmentIndex) }, for: .valueChanged)
        lab.translatesAutoresizingMaskIntoConstraints = false; seg.translatesAutoresizingMaskIntoConstraints = false
        wrap.translatesAutoresizingMaskIntoConstraints = false; wrap.addSubview(lab); wrap.addSubview(seg)
        NSLayoutConstraint.activate([
            wrap.heightAnchor.constraint(equalToConstant: 52),
            lab.leadingAnchor.constraint(equalTo: wrap.leadingAnchor, constant: 12), lab.centerYAnchor.constraint(equalTo: wrap.centerYAnchor),
            seg.trailingAnchor.constraint(equalTo: wrap.trailingAnchor, constant: -10), seg.centerYAnchor.constraint(equalTo: wrap.centerYAnchor),
            seg.widthAnchor.constraint(greaterThanOrEqualToConstant: 140)
        ])
        return wrap
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {}
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { if adsOn { toggleAds(true) } }
    static func drawLogo(size: CGFloat) -> UIImage {
        let r = UIGraphicsImageRenderer(size: CGSize(width: size, height: size))
        return r.image { ctx in
            let c = ctx.cgContext; UIColor.black.setFill(); c.fill(CGRect(x: 0, y: 0, width: size, height: size))
            let g = UIColor(red: 0.49, green: 0.66, blue: 0.32, alpha: 1); g.setStroke(); g.setFill()
            let cx = size/2, cy = size*0.38, rad = size*0.28
            let path = UIBezierPath()
            for i in 0..<6 {
                let a = CGFloat(i) * .pi / 3 - .pi / 2
                let p = CGPoint(x: cx + rad * cos(a), y: cy + rad * sin(a))
                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
            }
            path.close(); path.lineWidth = size*0.06; path.stroke()
            UIBezierPath(rect: CGRect(x: cx-size*0.08, y: size*0.42, width: size*0.16, height: size*0.14)).fill()
        }
    }
}
