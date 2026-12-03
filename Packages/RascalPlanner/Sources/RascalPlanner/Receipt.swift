import Foundation

// Reading a grocery receipt: the total, the store, the item lines, and which of them are things the planner
// prices. Pure text in, plain values out, so it is easy to test. Reading the photo itself is done by the app.

public struct ReceiptLine: Equatable {
    public let text: String
    public let price: Double
}

public struct ParsedReceipt: Equatable {
    public let store: String?
    public let total: Double?
    public let lines: [ReceiptLine]
}

/// A price seen on a receipt for something the planner knows, per base unit (g, ml or each).
public struct PriceObservation: Equatable {
    public let ingredientId: String
    public let unitPrice: Double
    public let line: String
}

public enum ReceiptParser {
    // Lines that carry a price but are not groceries.
    private static let notItems = [
        "SUBTOTAL", "SUB TOTAL", "TOTAL", "TAX", "CHANGE", "CASH", "VISA", "MASTERCARD", "DEBIT", "CREDIT", "BALANCE",
        "SAVINGS", "TENDER", "AMOUNT", "PAYMENT", "APPROVED", "COUPON", "YOU SAVED", "POINTS", "REWARDS", "FUEL",
        "AMEX", "DISCOVER", "ITEMS SOLD", "ITEM COUNT", "EBT", "SNAP",
    ]
    private static let stores = [
        "WALMART", "KROGER", "ALDI", "COSTCO", "TARGET", "SAFEWAY", "PUBLIX", "TRADER JOE", "WHOLE FOODS", "MEIJER",
        "H-E-B", "HEB", "SAM'S CLUB", "LIDL", "FOOD LION", "GIANT", "STOP & SHOP", "WEGMANS", "ALBERTSONS",
        "SAVE A LOT", "DOLLAR GENERAL", "AMAZON FRESH", "SPROUTS", "RALPHS", "VONS", "FRED MEYER", "WINCO", "HY-VEE",
    ]

    /// The price at the end of a line: "KROGER MILK 1GAL   3.49 F" -> ("KROGER MILK 1GAL", 3.49).
    static func splitPrice(_ raw: String) -> (text: String, price: Double)? {
        let line = raw.trimmingCharacters(in: .whitespaces)
        guard let re = try? NSRegularExpression(pattern: #"^(.*?)\s*(-)?\$?\s?(\d{1,4})[.,](\d{2})\s*(-)?\s*[A-Za-z]{0,2}$"#) else { return nil }
        let ns = line as NSString
        guard let m = re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
        func group(_ i: Int) -> String? {
            let r = m.range(at: i)
            return r.location == NSNotFound ? nil : ns.substring(with: r)
        }
        guard let whole = group(3), let cents = group(4), let value = Double("\(whole).\(cents)") else { return nil }
        let negative = group(2) != nil || group(5) != nil
        return ((group(1) ?? "").trimmingCharacters(in: .whitespaces), negative ? -value : value)
    }

    public static func parse(_ text: String) -> ParsedReceipt {
        let rawLines = text.split(whereSeparator: \.isNewline).map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let upperAll = rawLines.prefix(14).map { $0.uppercased() }
        let store = stores.first { name in upperAll.contains { $0.contains(name) } }
            .map { $0.capitalized }

        var items: [ReceiptLine] = []
        var totals: [Double] = []
        var biggest = 0.0
        for raw in rawLines {
            guard let (desc, price) = splitPrice(raw) else { continue }
            let u = raw.uppercased()
            biggest = max(biggest, price)
            let isTotalLine = (u.contains("TOTAL") || u.contains("BALANCE DUE") || u.contains("AMOUNT DUE"))
                && !u.contains("SUBTOTAL") && !u.contains("SUB TOTAL") && !u.contains("SAVINGS")
                && !u.contains("ITEMS") && !u.contains("NUMBER") && !u.contains("TAX")
            if isTotalLine { totals.append(price); continue }
            if notItems.contains(where: { u.contains($0) }) { continue }
            if price > 0, desc.contains(where: \.isLetter) { items.append(ReceiptLine(text: desc, price: price)) }
        }
        return ParsedReceipt(store: store, total: totals.last, lines: items)
    }

    // MARK: Matching receipt lines to ingredients

    private static let stop: Set<String> = [
        "org", "organic", "fresh", "the", "of", "and", "brand", "gv", "great", "value", "sel", "select", "kroger", "store",
        "bag", "lb", "lbs", "oz", "ct", "pk", "pack", "each", "ea", "lg", "large", "sm", "small", "med", "family", "size",
        "in", "dried", "canned", "frozen", "whole", "natural",
    ]
    private static let expand: [String: String] = [
        "yel": "yellow", "chkn": "chicken", "chk": "chicken", "bnls": "boneless", "brst": "breast", "thgh": "thigh",
        "grnd": "ground", "bf": "beef", "tmto": "tomato", "pot": "potato", "sw": "sweet", "brn": "brown", "blk": "black",
        "pep": "pepper", "grlc": "garlic", "chdr": "cheddar", "cheddr": "cheddar", "mozz": "mozzarella",
        "parm": "parmesan", "veg": "vegetable", "evoo": "olive", "grn": "green", "wht": "white", "ylw": "yellow",
    ]

    static func tokens(_ s: String, dropParentheses: Bool = false) -> Set<String> {
        var text = s.lowercased()
        if dropParentheses {
            while let open = text.firstIndex(of: "("), let close = text[open...].firstIndex(of: ")") {
                text.removeSubrange(open...close)
            }
        }
        var out = Set<String>()
        for raw in text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            var t = String(raw)
            if t.contains(where: \.isNumber) { continue }                       // sizes like 3lb, 16oz, 12ct
            t = expand[t] ?? t
            if stop.contains(t) { continue }
            // plural -> singular: tomatoes/potatoes/peaches lose "es"; onions/limes/eggs lose "s"
            if t.count > 4, ["oes", "ches", "shes", "xes", "sses"].contains(where: { t.hasSuffix($0) }) { t.removeLast(2) }
            else if t.count > 3, t.hasSuffix("s"), !t.hasSuffix("ss") { t.removeLast() }
            out.insert(t)
        }
        return out
    }

    /// Prices for every receipt line that clearly names an ingredient the planner knows. A line is only used if
    /// its price is plausible for one pack of that ingredient (between half and double the usual pack price),
    /// so multi-buys and odd sizes don't distort the estimate.
    public static func observations(from receipt: ParsedReceipt, catalog: [Ingredient]) -> [PriceObservation] {
        let known = catalog.filter { !$0.free && !$0.packs.isEmpty }.map { ($0, tokens($0.name, dropParentheses: true)) }
        var best: [String: (score: Double, size: Int, obs: PriceObservation)] = [:]
        for line in receipt.lines {
            let lt = tokens(line.text)
            guard !lt.isEmpty else { continue }
            var pick: (ing: Ingredient, score: Double, size: Int)? = nil
            for (ing, it) in known where !it.isEmpty {
                let overlap = Double(it.intersection(lt).count)
                let score = overlap / Double(it.count)
                let needed = it.count <= 2 ? 1.0 : 0.66
                guard score >= needed else { continue }
                if pick == nil || score > pick!.score || (score == pick!.score && it.count > pick!.size) {
                    pick = (ing, score, it.count)
                }
            }
            guard let hit = pick else { continue }
            let pack = hit.ing.packs.first(where: { $0.isDefault }) ?? hit.ing.packs[0]
            let ratio = line.price / pack.seedPrice
            guard ratio >= 0.5, ratio <= 2.0, pack.qty > 0 else { continue }
            let obs = PriceObservation(ingredientId: hit.ing.id, unitPrice: line.price / pack.qty, line: line.text)
            if let old = best[hit.ing.id], old.score >= hit.score { continue }
            best[hit.ing.id] = (hit.score, hit.size, obs)
        }
        return best.values.map { $0.obs }.sorted { $0.ingredientId < $1.ingredientId }
    }

    /// The price rows to give the planner for the prices learned from receipts.
    public static func priceRows(_ unitPrices: [String: Double]) -> [PriceRow] {
        unitPrices.sorted { $0.key < $1.key }.map {
            PriceRow(ingredientId: $0.key, region: "national", unitPrice: $0.value, source: "receipt", confidence: "medium")
        }
    }
}

extension DataBundle {
    /// The same bundle with extra price rows on top (they win over earlier rows for the same ingredient).
    public func adding(prices extra: [PriceRow]) -> DataBundle {
        DataBundle(version: version, catalog: catalog, prices: prices + extra, recipes: recipes, details: details)
    }
}
