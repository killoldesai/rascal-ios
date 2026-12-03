import XCTest
@testable import RascalPlanner

final class ReceiptTests: XCTestCase {
    static let sample = """
    KROGER
    123 MAIN ST
    12/01/2026  5:42 PM
    ORG YEL ONION 3LB      2.49 F
    GARLIC HEAD            0.79 F
    LG EGGS 12CT           2.89 F
    CHKN THGH BNLS        7.40 F
    TORTILLA CHIPS         3.29 T
    TORTILLA CHIPS         3.29 T
    LIME                   0.50 F
    COUPON                -1.00
    SUBTOTAL              20.15
    TAX                    0.41
    TOTAL                 20.56
    VISA TEND             20.56
    CHANGE                 0.00
    """

    func ingredient(_ id: String, _ name: String, packQty: Double, price: Double) -> Ingredient {
        Ingredient(id: id, name: name, category: "produce", free: false,
                   packs: [Pack(label: "pack", qty: packQty, seedPrice: price, isDefault: true)])
    }

    var catalog: [Ingredient] {
        [ingredient("yellow_onion", "Yellow onions", packQty: 1361, price: 2.69),
         ingredient("garlic", "Garlic", packQty: 10, price: 0.79),
         ingredient("egg", "Eggs", packQty: 12, price: 2.89),
         ingredient("chicken_thigh", "Chicken thighs (boneless)", packQty: 907, price: 7.49),
         ingredient("chicken_broth", "Chicken broth", packQty: 946, price: 2.49),
         ingredient("lime", "Limes", packQty: 1, price: 0.5)]
    }

    func testSplitsPricesAndFlags() {
        XCTAssertEqual(ReceiptParser.splitPrice("KROGER MILK 1GAL   3.49 F")?.text, "KROGER MILK 1GAL")
        XCTAssertEqual(ReceiptParser.splitPrice("KROGER MILK 1GAL   3.49 F")?.price, 3.49)
        XCTAssertEqual(ReceiptParser.splitPrice("COUPON  1.00-")?.price, -1.0)
        XCTAssertEqual(ReceiptParser.splitPrice("TOTAL $41,80")?.price, 41.80)
        XCTAssertNil(ReceiptParser.splitPrice("THANK YOU FOR SHOPPING"))
    }

    func testFindsTotalStoreAndItems() {
        let r = ReceiptParser.parse(Self.sample)
        XCTAssertEqual(r.total, 20.56)                       // not the subtotal, not the card line
        XCTAssertEqual(r.store, "Kroger")
        XCTAssertEqual(r.lines.count, 7)                      // groceries only, no coupon, tax or tender
        XCTAssertFalse(r.lines.contains { $0.text.contains("COUPON") || $0.text.contains("VISA") })
    }

    func testMatchesAbbreviatedLinesToIngredients() {
        let obs = ReceiptParser.observations(from: ReceiptParser.parse(Self.sample), catalog: catalog)
        let byId = Dictionary(uniqueKeysWithValues: obs.map { ($0.ingredientId, $0) })
        XCTAssertEqual(Set(byId.keys), ["chicken_thigh", "egg", "garlic", "lime", "yellow_onion"])
        XCTAssertEqual(byId["yellow_onion"]!.unitPrice, 2.49 / 1361, accuracy: 1e-9)
        XCTAssertEqual(byId["egg"]!.unitPrice, 2.89 / 12, accuracy: 1e-9)
        XCTAssertNil(byId["chicken_broth"])                  // "chicken" alone must not match "chicken broth"
    }

    func testIgnoresImplausiblePrices() {
        let r = ParsedReceipt(store: nil, total: nil, lines: [ReceiptLine(text: "GARLIC HEAD", price: 9.99)])
        XCTAssertTrue(ReceiptParser.observations(from: r, catalog: catalog).isEmpty)     // 12x the usual pack price
    }

    func testReceiptPricesBecomePlannerRows() {
        let rows = ReceiptParser.priceRows(["egg": 0.24, "garlic": 0.08])
        XCTAssertEqual(rows.map { $0.ingredientId }, ["egg", "garlic"])
        XCTAssertTrue(rows.allSatisfy { $0.source == "receipt" && $0.region == "national" })
    }
}
