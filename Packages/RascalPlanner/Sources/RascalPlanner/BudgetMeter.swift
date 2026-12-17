import Foundation

/// What the Plan screen's budget meter draws: a track from $0 to the budget (or a bit past it when the week
/// costs more), a band for the week's cost range and a tick at the middle estimate.
/// Pure numbers in, pure numbers out, so it can be tested without any UI.
public struct BudgetMeter: Equatable {
    public enum State: Equatable {
        case under      // even the high estimate fits
        case close      // the range crosses the budget but the middle estimate still fits
        case over       // the middle estimate is above the budget (same rule the planner uses for "over_budget")
    }

    public let state: State
    /// Dollar value at the right end of the track.
    public let trackMax: Double
    /// All of these are fractions of the track, 0...1.
    public let bandStart: Double
    public let bandEnd: Double
    public let midMark: Double
    public let budgetMark: Double
    /// One line for the card, e.g. "$42–$50 under your $70 budget".
    public let headline: String

    /// A band narrower than this (as a fraction of the track) is drawn this wide so a tiny cost stays visible.
    static let minBandWidth = 0.03

    /// nil when there is no usable budget: the card then shows only the cost, as before.
    public init?(low: Double, mid: Double, high: Double, budget: Double?) {
        guard let budget, budget > 0 else { return nil }
        let lo = max(0, min(low, high))
        let hi = max(lo, max(low, high))
        let md = min(max(mid, lo), hi)
        let track = max(budget, hi * 1.1)

        trackMax = track
        bandStart = lo / track
        bandEnd = min(1, max(hi / track, bandStart + Self.minBandWidth))
        midMark = md / track
        budgetMark = budget / track

        let b = Int(budget.rounded())
        if md > budget {
            state = .over
            headline = "$\(max(1, Int((md - budget).rounded()))) over your $\(b) budget"
        } else if hi <= budget {
            state = .under
            let from = Int((budget - hi).rounded())
            let to = Int((budget - lo).rounded())
            headline = from == to ? "About $\(from) under your $\(b) budget"
                                  : "$\(from)–$\(to) under your $\(b) budget"
        } else {
            state = .close
            headline = "Close to your $\(b) budget"
        }
    }

    /// For VoiceOver: the whole meter as one sentence.
    public func spokenSummary(low: Double, high: Double) -> String {
        "Dinners cost \(Int(low.rounded())) to \(Int(high.rounded())) dollars. \(headline)"
    }
}
