import Foundation

/// Swift facade over FCEngine (ObjC++ -> Stockfish).
enum EngineBridge {
    static func start() {
        FCEngine.start()
    }

    static func go(fen: String, depth: Int, elo: Int, multipv: Int,
                   done: @escaping ([(move: String, scoreCp: Int?, mate: Int?)]) -> Void) {
        FCEngine.go(withFEN: fen, depth: Int32(depth), elo: Int32(elo), multipv: Int32(multipv)) { lines in
            var out: [(move: String, scoreCp: Int?, mate: Int?)] = []
            for L in lines {
                let mv = L.move as String
                guard !mv.isEmpty else { continue }
                var scoreCp: Int? = nil
                var mate: Int? = nil
                if L.hasScore {
                    if L.isMate { mate = Int(L.score) }
                    else { scoreCp = Int(L.score) }
                }
                out.append((mv, scoreCp, mate))
            }
            done(out)
        }
    }
}
