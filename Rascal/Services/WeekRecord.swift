import Foundation
import RascalPlanner

/// One planned week in the history: what it was planned to cost, and what the receipt said.
struct WeekRecord: Codable, Identifiable {
    var id = UUID()
    var finished: Date
    var dinners: Int
    var dinnerCost: Double       // the plan's cost for the week's dinners
    var registerPlanned: Double  // what the grocery list said you'd pay at the register
    var budget: Double?
    var actual: Double?          // the receipt total(s), if there were any
    var receipts: Int? = nil     // how many receipts make up `actual`
    var store: String?

    var underBudget: Bool { budget.map { dinnerCost <= $0 } ?? true }
    /// What you kept compared with the plan: positive when the receipt was lower.
    var stashed: Double { actual.map { max(0, registerPlanned - $0) } ?? 0 }
}

/// What the reveal screen shows after a receipt is read.
struct ReceiptResult {
    let store: String?
    let date: Date
    let planned: Double
    let actual: Double           // all of this week's receipts added up
    let receipts: Int
    let itemsLearned: Int
    let roast: String
    var stashed: Double { max(0, planned - actual) }
    var over: Double { max(0, actual - planned) }
}

/// Rascal's receipt roasts: kind, and built from what is actually on the receipt.
enum Roast {
    static func line(parsed: ParsedReceipt?, actual: Double, planned: Double) -> String {
        if let lines = parsed?.lines, !lines.isEmpty {
            var counts: [String: Int] = [:]
            for l in lines { counts[l.text.lowercased(), default: 0] += 1 }
            if let (name, n) = counts.max(by: { $0.value < $1.value }), n >= 2 {
                return "\(n == 2 ? "Two" : "\(n)") of the \(pretty(name)). Bold. Respect."
            }
            if let big = lines.max(by: { $0.price < $1.price }), lines.count >= 3 {
                return "\(pretty(big.text)) at $\(String(format: "%.2f", big.price)) was the main character of this haul."
            }
        }
        if actual <= planned { return "Under the plan. Rascal is calling that a clean heist." }
        return "A little over plan. Rascal is choosing to blame the snacks."
    }

    private static func pretty(_ s: String) -> String {
        s.split(separator: " ").map { $0.prefix(1).uppercased() + $0.dropFirst().lowercased() }.joined(separator: " ")
    }
}
