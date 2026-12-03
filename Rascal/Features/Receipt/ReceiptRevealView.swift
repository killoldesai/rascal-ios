import SwiftUI

/// Planned against actual, what you kept, what Rascal learned, and a roast.
struct ReceiptRevealView: View {
    @Environment(PlanStore.self) private var store
    var onDone: () -> Void

    private var result: ReceiptResult? { store.lastReceipt }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                if let r = result {
                    header(r)
                    amounts(r)
                    verdict(r)
                    if r.receipts > 1 {
                        Text("Adding up \(r.receipts) receipts")
                            .font(.rascal(14, .heavy)).foregroundStyle(Theme.inkSoft)
                    } else if r.actual < r.planned * 0.5 {
                        Text("That's well under the plan. If you shopped in more than one place, add the other receipts and I'll add them up.")
                            .font(.rascal(14, .semibold)).multilineTextAlignment(.center)
                            .accessibilityIdentifier("reveal.partial")
                    }
                    if r.itemsLearned > 0 {
                        Text("Prices updated for \(r.itemsLearned) item\(r.itemsLearned == 1 ? "" : "s")")
                            .font(.rascal(15, .heavy))
                            .accessibilityIdentifier("reveal.learned")
                    }
                    roast(r)
                    HStack(spacing: 12) {
                        ShareLink(item: shareText(r)) {
                            Text("Share")
                                .font(.rascal(19, .heavy))
                                .frame(maxWidth: .infinity, minHeight: 60)
                                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
                                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.sunshineShade).offset(y: 5))
                        }
                        .accessibilityIdentifier("reveal.share")
                        Button("Into the Stash", action: onDone)
                            .buttonStyle(ChunkyButtonStyle(fill: Theme.ink, text: .white, shade: Color(hex: 0x0B0F1A)))
                            .accessibilityIdentifier("reveal.done")
                    }
                } else {
                    Text("No receipt yet.").font(.rascal(18, .heavy))
                    Button("Back", action: onDone).buttonStyle(ChunkyButtonStyle(shade: Theme.sunshineShade))
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 28)
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.sunshine.ignoresSafeArea())
    }

    private func header(_ r: ReceiptResult) -> some View {
        VStack(spacing: 6) {
            RascalAnimation(loop: r.over > r.planned * 0.15 ? "shocked-receipt" : "happy-dance", height: 150)
            Text("Receipt · \(r.store ?? "Your shop") · \(r.date.formatted(.dateTime.month(.abbreviated).day()))")
                .font(.rascal(15, .heavy))
                .accessibilityIdentifier("reveal.title")
        }
    }

    private func amounts(_ r: ReceiptResult) -> some View {
        HStack(spacing: 12) {
            amountCard("PLANNED", r.planned, fill: Color(hex: 0xF5F3EC), id: "reveal.planned")
            amountCard("ACTUAL", r.actual, fill: Color(hex: 0xDDF5EC), id: "reveal.actual")
        }
    }

    private func amountCard(_ label: String, _ value: Double, fill: Color, id: String) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.rascal(13, .heavy)).foregroundStyle(Theme.inkSoft)
            Text("$\(String(format: "%.2f", value))")
                .font(.rascal(30))
                .accessibilityIdentifier(id)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(fill))
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.sunshineShade).offset(y: 5))
    }

    private func verdict(_ r: ReceiptResult) -> some View {
        let under = r.stashed > 0
        return Text(under ? "+$\(String(format: "%.2f", r.stashed)) stashed"
                          : (r.over > 0 ? "$\(String(format: "%.2f", r.over)) over the plan" : "Right on the plan"))
            .font(.rascal(20, .heavy))
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Capsule().fill(under ? Theme.mint : Color(hex: 0xFFE28A)))
            .accessibilityIdentifier("reveal.verdict")
    }

    private func roast(_ r: ReceiptResult) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("RASCAL ROASTS YOUR RECEIPT")
                .font(.rascal(12, .heavy))
                .foregroundStyle(Color(hex: 0xFFE28A))
            Text("“\(r.roast)”")
                .font(.rascal(20, .semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("reveal.roast")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Theme.ink))
    }

    private func shareText(_ r: ReceiptResult) -> String {
        let base = "I planned $\(String(format: "%.2f", r.planned)) and spent $\(String(format: "%.2f", r.actual)) on groceries with Rascal."
        return r.stashed > 0 ? base + " That's $\(String(format: "%.2f", r.stashed)) stashed." : base
    }
}
