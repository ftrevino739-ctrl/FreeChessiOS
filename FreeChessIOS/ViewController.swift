import UIKit
import WebKit

/// FreeChess iOS — WebView + executor-style menu (v1.4)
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
    private let dim = UIView()
    private let panel = UIView()
    private let stack = UIStackView()
    private let status = UILabel()
    private var open = false

    // Assistant Modifications
    private var assistantOn = true
    private var elo: Float = 1500
    private var useMaia = false
    private var autoPlay = false
    private var delay: Float = 0.8
    private var arrowCount = 1
    private var showWinPct = false
    private var showEvalBar = true
    private var moveAnalysis = true
    // Environment
    private var adsOn = false

    private var eloLabel: UILabel!
    private var delayLabel: UILabel!
    private var arrowLabel: UILabel!
    private var autoTimer: Timer?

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
        closeBtn.titleLabel?.font = .systemFont(ofSize: 18, weight: .bold)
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
        let logoView = UIImageView(image: UIImage(named: "Logo") ?? Self.drawLogo(size: 72))
        logoView.contentMode = .scaleAspectFit
        logoView.translatesAutoresizingMaskIntoConstraints = false
        logoView.heightAnchor.constraint(equalToConstant: 72).isActive = true
        stack.addArrangedSubview(logoView)

        let title = UILabel()
        title.text = "FREECHESS 1.4"
        title.textColor = green
        title.font = .systemFont(ofSize: 22, weight: .bold)
        title.textAlignment = .center
        stack.addArrangedSubview(title)

        stack.addArrangedSubview(section("ASSISTANT"))
        stack.addArrangedSubview(sw("Enabled", assistantOn) { [weak self] v in self?.assistantOn = v })

        eloLabel = valueLab("ELO: \(Int(elo))")
        stack.addArrangedSubview(eloLabel)
        stack.addArrangedSubview(slider(elo, 800, 3000) { [weak self] v in
            self?.elo = v
            self?.eloLabel.text = "ELO: \(Int(v))"
        })

        stack.addArrangedSubview(sw("Maia (human-like)", useMaia) { [weak self] v in self?.useMaia = v })
        stack.addArrangedSubview(sw("Auto Play", autoPlay) { [weak self] v in
            self?.autoPlay = v
            if v { self?.startAuto() } else { self?.stopAuto() }
        })

        delayLabel = valueLab(String(format: "Delay: %.1fs", delay))
        stack.addArrangedSubview(delayLabel)
        stack.addArrangedSubview(slider(delay, 0.2, 3.0) { [weak self] v in
            self?.delay = v
            self?.delayLabel.text = String(format: "Delay: %.1fs", v)
        })

        arrowLabel = valueLab("Arrows: \(arrowCount)")
        stack.addArrangedSubview(arrowLabel)
        let step = UIStepper()
        step.minimumValue = 1; step.maximumValue = 3; step.value = Double(arrowCount)
        step.addAction(UIAction { [weak self] a in
            guard let s = a.sender as? UIStepper else { return }
            self?.arrowCount = Int(s.value)
            self?.arrowLabel.text = "Arrows: \(Int(s.value))"
        }, for: .valueChanged)
        stack.addArrangedSubview(padded(step))

        stack.addArrangedSubview(sw("Show Win %", showWinPct) { [weak self] v in self?.showWinPct = v })
        stack.addArrangedSubview(sw("Eval Bar", showEvalBar) { [weak self] v in self?.showEvalBar = v })
        stack.addArrangedSubview(sw("Move Analysis", moveAnalysis) { [weak self] v in self?.moveAnalysis = v })

        stack.addArrangedSubview(section("ACTIONS"))
        stack.addArrangedSubview(btn("Analyze board (arrows)") { [weak self] in self?.runAnalyze() })
        stack.addArrangedSubview(btn("Play best move") { [weak self] in self?.runPlayMove() })

        stack.addArrangedSubview(section("ENVIRONMENT"))
        stack.addArrangedSubview(sw("Hide Ads", adsOn) { [weak self] v in
            self?.adsOn = v
            self?.toggleAds(v)
        })
        stack.addArrangedSubview(btn("Reload page") { [weak self] in self?.web.reload() })

        status.text = "FreeChess 1.4 — toca la orbe"
        status.textColor = UIColor.white.withAlphaComponent(0.5)
        status.font = .systemFont(ofSize: 12)
        status.textAlignment = .center
        status.numberOfLines = 3
        stack.addArrangedSubview(status)

        let note = UILabel()
        note.text = "Stockfish embebido. Analyze lee FEN del tablero y dibuja multipv real. Auto Play ejecuta la mejor línea."
        note.textColor = UIColor.white.withAlphaComponent(0.35)
        note.font = .systemFont(ofSize: 11)
        note.numberOfLines = 0
        stack.addArrangedSubview(note)
    }

    private func setupOrb() {
        orb.frame = CGRect(x: 0, y: 0, width: 64, height: 64)
        orb.backgroundColor = .black
        orb.layer.cornerRadius = 32
        orb.clipsToBounds = true
        orb.layer.borderWidth = 2.5
        orb.layer.borderColor = green.cgColor
        let orbImg = UIImage(named: "Logo") ?? Self.drawLogo(size: 64)
        orb.setImage(orbImg, for: .normal)
        orb.imageView?.contentMode = .scaleAspectFill
        orb.adjustsImageWhenHighlighted = false
        orb.addTarget(self, action: #selector(orbTap), for: .touchUpInside)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(orbPan(_:)))
        pan.cancelsTouchesInView = false
        orb.addGestureRecognizer(pan)
        view.addSubview(orb)
        DispatchQueue.global(qos: .utility).async { EngineBridge.start() }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        web.frame = view.bounds
        dim.frame = view.bounds
        let m: CGFloat = 16
        panel.frame = CGRect(x: m, y: view.safeAreaInsets.top + 6,
                             width: view.bounds.width - m * 2,
                             height: view.bounds.height - view.safeAreaInsets.top - view.safeAreaInsets.bottom - 12)
        if let b = panel.viewWithTag(9001) {
            b.frame = CGRect(x: panel.bounds.width - 48, y: 12, width: 36, height: 36)
        }
        if let scroll = panel.subviews.first(where: { $0 is UIScrollView }) as? UIScrollView {
            scroll.frame = CGRect(x: 14, y: 52, width: panel.bounds.width - 28, height: panel.bounds.height - 66)
            let h = max(stack.systemLayoutSizeFitting(CGSize(width: scroll.bounds.width, height: 0)).height, 900)
            stack.frame = CGRect(x: 0, y: 0, width: scroll.bounds.width, height: h)
            scroll.contentSize = CGSize(width: scroll.bounds.width, height: h)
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

    private func extractFEN(completion: @escaping (String?) -> Void) {
        let js = """
        (function(){
          function pieceChar(cls){
            var m=cls.match(/\\b([wb])([prnbqk])\\b/i);
            if(!m) return null;
            var c=m[2].toLowerCase();
            return m[1].toLowerCase()==='w' ? c.toUpperCase() : c;
          }
          function squareOf(el){
            var ds=el.getAttribute('data-square');
            if(ds && /^[a-h][1-8]$/.test(ds)) return ds;
            var cl=el.className||'';
            var m=cl.match(/square-([a-h][1-8])/);
            if(m) return m[1];
            m=cl.match(/\\b([a-h][1-8])\\b/);
            return m ? m[1] : null;
          }
          var board=document.querySelector('wc-chess-board')
                    ||document.querySelector('[class*=\"board\"]')
                    ||document.querySelector('#board-layout-chessboard');
          if(!board) return JSON.stringify({ok:false,err:'no board'});
          var root = board.shadowRoot || board;
          var pieces = root.querySelectorAll('[class*=\"piece\"], .piece');
          var map = {};
          pieces.forEach(function(el){
            var sq = squareOf(el);
            var ch = pieceChar(el.className||'');
            if(sq && ch) map[sq]=ch;
          });
          var ranks=[];
          for(var r=8;r>=1;r--){
            var row='', empty=0;
            for(var f=0;f<8;f++){
              var sq=String.fromCharCode(97+f)+r;
              if(map[sq]){ if(empty){row+=empty;empty=0;} row+=map[sq]; }
              else empty++;
            }
            if(empty) row+=empty;
            ranks.push(row);
          }
          var fen = ranks.join('/')+' w - - 0 1';
          return JSON.stringify({ok:true,fen:fen,count:Object.keys(map).length});
        })();
        """
        web.evaluateJavaScript(js) { result, err in
            guard err == nil, let s = result as? String,
                  let data = s.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let ok = obj["ok"] as? Bool, ok,
                  let fen = obj["fen"] as? String else {
                completion(nil)
                return
            }
            completion(fen)
        }
    }

    private func drawArrows(uciMoves: [String], completion: ((String) -> Void)? = nil) {
        let n = min(arrowCount, uciMoves.count)
        let movesJSON = (try? String(data: JSONSerialization.data(withJSONObject: Array(uciMoves.prefix(n))), encoding: .utf8)) ?? "[]"
        let js = """
        (function(){
          var old=document.getElementById('fc-arrows'); if(old) old.remove();
          var board=document.querySelector('wc-chess-board')
                    ||document.querySelector('[class*=\"board\"]')
                    ||document.querySelector('#board-layout-chessboard');
          if(!board) return 'no-board';
          var rect=board.getBoundingClientRect();
          var size=Math.min(rect.width, rect.height);
          if(size<40) return 'tiny';
          var svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
          svg.id='fc-arrows';
          svg.setAttribute('style','position:absolute;left:'+rect.left+'px;top:'+rect.top+'px;width:'+size+'px;height:'+size+'px;pointer-events:none;z-index:9999;');
          svg.setAttribute('viewBox','0 0 8 8');
          var defs=document.createElementNS('http://www.w3.org/2000/svg','defs');
          var mk=document.createElementNS('http://www.w3.org/2000/svg','marker');
          mk.setAttribute('id','fc-ah'); mk.setAttribute('markerWidth','4'); mk.setAttribute('markerHeight','4');
          mk.setAttribute('refX','3'); mk.setAttribute('refY','2'); mk.setAttribute('orient','auto');
          var tri=document.createElementNS('http://www.w3.org/2000/svg','path');
          tri.setAttribute('d','M0,0 L4,2 L0,4 Z'); tri.setAttribute('fill','#81a851');
          mk.appendChild(tri); defs.appendChild(mk); svg.appendChild(defs);
          var moves=\(movesJSON);
          function sq(s){ return {x:s.charCodeAt(0)-97+0.5, y:8-(s.charCodeAt(1)-48)+0.5}; }
          moves.forEach(function(m,i){
            if(!m||m.length<4) return;
            var a=sq(m.slice(0,2)), b=sq(m.slice(2,4));
            var line=document.createElementNS('http://www.w3.org/2000/svg','line');
            line.setAttribute('x1',a.x); line.setAttribute('y1',a.y);
            line.setAttribute('x2',b.x); line.setAttribute('y2',b.y);
            line.setAttribute('stroke','#81a851');
            line.setAttribute('stroke-width', i===0 ? 0.22 : 0.14);
            line.setAttribute('stroke-opacity', i===0 ? 0.95 : 0.65);
            line.setAttribute('marker-end','url(#fc-ah)');
            svg.appendChild(line);
          });
          document.documentElement.appendChild(svg);
          return 'ok:'+moves.length;
        })();
        """
        web.evaluateJavaScript(js) { r, _ in completion?(r as? String ?? "?") }
    }

    private func runAnalyze() {
        guard assistantOn else { setStatus("Assistant off"); return }
        setStatus("Extrayendo FEN…")
        extractFEN { [weak self] fen in
            guard let self = self else { return }
            guard let fen = fen else { self.setStatus("No FEN — ¿tablero visible?"); return }
            self.setStatus("Stockfish…")
            let depth = self.useMaia ? 8 : 12
            let elo = self.useMaia ? min(Int(self.elo), 1800) : Int(self.elo)
            EngineBridge.go(fen: fen, depth: depth, elo: elo, multipv: self.arrowCount) { lines in
                let moves = lines.map { $0.move }
                guard !moves.isEmpty else { self.setStatus("Sin líneas"); return }
                self.drawArrows(uciMoves: moves) { _ in
                    let top = lines[0]
                    var msg = "\(top.move)"
                    if let cp = top.scoreCp { msg += String(format: "  %.2f", Double(cp)/100.0) }
                    if let mate = top.mate { msg += "  M\(mate)" }
                    self.setStatus("→ \(msg)")
                }
            }
        }
    }

    private func runPlayMove() {
        guard assistantOn else { setStatus("Assistant off"); return }
        setStatus("Calculando…")
        extractFEN { [weak self] fen in
            guard let self = self else { return }
            guard let fen = fen else { self.setStatus("No FEN"); return }
            EngineBridge.go(fen: fen, depth: 12, elo: Int(self.elo), multipv: 1) { lines in
                guard let mv = lines.first?.move, mv.count >= 4 else {
                    self.setStatus("Sin move"); return
                }
                let from = String(mv.prefix(2))
                let to = String(mv.dropFirst(2).prefix(2))
                let js = """
                (function(){
                  function clickSq(sq){
                    var el=document.querySelector('[data-square="'+sq+'"]')
                         ||document.querySelector('.square-'+sq)
                         ||document.querySelector('[class*="'+sq+'"]');
                    if(!el) return false;
                    el.dispatchEvent(new MouseEvent('mousedown',{bubbles:true}));
                    el.dispatchEvent(new MouseEvent('mouseup',{bubbles:true}));
                    el.click();
                    return true;
                  }
                  if(!clickSq('\(from)')) return 'no-from';
                  setTimeout(function(){ clickSq('\(to)'); }, 120);
                  return 'played:\(mv)';
                })();
                """
                self.web.evaluateJavaScript(js) { r, _ in
                    self.setStatus("Played \(mv) \(r as? String ?? "")")
                }
            }
        }
    }

    private func startAuto() {
        stopAuto()
        autoTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(delay), repeats: true) { [weak self] _ in
            self?.runPlayMove()
        }
    }
    private func stopAuto() {
        autoTimer?.invalidate()
        autoTimer = nil
    }

    private func toggleAds(_ on: Bool) {
        let js: String
        if on {
            js = "(function(){var s=document.getElementById('fc-ads');if(s)return;s=document.createElement('style');s.id='fc-ads';s.textContent='[class*=\"ad-container\"],[id*=\"google_ads\"],iframe[src*=\"doubleclick\"],iframe[src*=\"googlesyndication\"]{display:none!important}';document.documentElement.appendChild(s);})();"
        } else {
            js = "(function(){var s=document.getElementById('fc-ads');if(s)s.remove();})();"
        }
        web.evaluateJavaScript(js) { [weak self] _, _ in
            self?.setStatus(on ? "Ads ocultos" : "Ads visibles")
        }
    }

    private func setStatus(_ t: String) {
        DispatchQueue.main.async { self.status.text = t }
    }

    private func section(_ t: String) -> UILabel {
        let l = UILabel()
        l.text = t
        l.textColor = green
        l.font = .systemFont(ofSize: 12, weight: .bold)
        return l
    }
    private func valueLab(_ t: String) -> UILabel {
        let l = UILabel()
        l.text = t
        l.textColor = .white
        l.font = .systemFont(ofSize: 14, weight: .medium)
        return l
    }
    private func sw(_ title: String, _ on: Bool, _ handler: @escaping (Bool) -> Void) -> UIView {
        let row = UIView()
        row.backgroundColor = rowBg
        row.layer.cornerRadius = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        row.heightAnchor.constraint(equalToConstant: 48).isActive = true
        let lab = UILabel()
        lab.text = title; lab.textColor = .white; lab.font = .systemFont(ofSize: 15, weight: .semibold)
        let s = UISwitch(); s.isOn = on; s.onTintColor = green
        s.addAction(UIAction { _ in handler(s.isOn) }, for: .valueChanged)
        lab.translatesAutoresizingMaskIntoConstraints = false
        s.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(lab); row.addSubview(s)
        NSLayoutConstraint.activate([
            lab.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: 14),
            lab.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            s.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -14),
            s.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }
    private func slider(_ v: Float, _ minV: Float, _ maxV: Float, _ h: @escaping (Float) -> Void) -> UISlider {
        let s = UISlider()
        s.minimumValue = minV; s.maximumValue = maxV; s.value = v
        s.minimumTrackTintColor = green
        s.addAction(UIAction { a in
            guard let sl = a.sender as? UISlider else { return }
            h(sl.value)
        }, for: .valueChanged)
        return s
    }
    private func btn(_ title: String, _ handler: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.setTitleColor(.white, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        b.backgroundColor = green.withAlphaComponent(0.35)
        b.layer.cornerRadius = 12
        b.layer.borderWidth = 1
        b.layer.borderColor = green.cgColor
        b.contentEdgeInsets = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        b.addAction(UIAction { _ in handler() }, for: .touchUpInside)
        return b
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
            hex.close(); hex.stroke()
            c.setFillColor(g)
            let body = UIBezierPath()
            body.move(to: CGPoint(x: cx - size*0.14, y: size*0.78))
            body.addLine(to: CGPoint(x: cx + size*0.14, y: size*0.78))
            body.addLine(to: CGPoint(x: cx + size*0.11, y: size*0.55))
            body.addLine(to: CGPoint(x: cx - size*0.11, y: size*0.55))
            body.close(); body.fill()
            UIBezierPath(roundedRect: CGRect(x: cx - size*0.08, y: size*0.42, width: size*0.16, height: size*0.14), cornerRadius: 2).fill()
            UIBezierPath(rect: CGRect(x: cx - size*0.025, y: size*0.22, width: size*0.05, height: size*0.22)).fill()
            UIBezierPath(rect: CGRect(x: cx - size*0.09, y: size*0.28, width: size*0.18, height: size*0.045)).fill()
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        setStatus("v1.4 listo — toca la orbe")
        if adsOn { toggleAds(true) }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {}
}
