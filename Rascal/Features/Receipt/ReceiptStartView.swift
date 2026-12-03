import SwiftUI
import PhotosUI

/// "Got your receipt?" Scan it, pick a photo, or just type the total. Read on the phone, never uploaded.
struct ReceiptStartView: View {
    @Environment(PlanStore.self) private var store
    var onBack: () -> Void
    var onDone: () -> Void

    @State private var reading = false
    @State private var message: String?
    @State private var showCamera = false
    @State private var photo: PhotosPickerItem?
    @State private var typing = false
    @State private var typed = ""

    private let stubbed = ProcessInfo.processInfo.arguments.contains("-stub-receipt")

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Back", action: onBack).font(.rascal(17, .heavy))
                    .accessibilityIdentifier("receipt.back")
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Got your receipt?")
                        .font(.rascal(32))
                        .accessibilityIdentifier("receipt.title")
                    Text("Show me what you really spent. I'll compare it with the plan and learn the prices you actually pay.")
                        .font(.rascal(16, .semibold))
                    Text("Your receipt is read on this phone. Nothing is uploaded or saved except the prices.")
                        .font(.rascal(13, .semibold))
                        .foregroundStyle(Theme.ink.opacity(0.7))

                    if reading {
                        HStack(spacing: 12) {
                            ProgressView()
                            Text("Reading your receipt…").font(.rascal(16, .heavy))
                        }
                        .padding(.vertical, 12)
                        .accessibilityIdentifier("receipt.reading")
                    } else {
                        actions
                    }

                    if let message {
                        Text(message)
                            .font(.rascal(15, .heavy))
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white))
                            .accessibilityIdentifier("receipt.message")
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 28)
            }
        }
        .foregroundStyle(Theme.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.mint.ignoresSafeArea())
        .fullScreenCover(isPresented: $showCamera) {
            ReceiptCamera(onScan: { images in showCamera = false; read(images) }, onCancel: { showCamera = false })
                .ignoresSafeArea()
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    read([image])
                } else {
                    message = "I couldn't open that photo. Try another, or type the total."
                }
                photo = nil
            }
        }
    }

    private var actions: some View {
        VStack(spacing: 12) {
            if ReceiptCamera.isSupported {
                Button("Scan with the camera") { showCamera = true }
                    .buttonStyle(ChunkyButtonStyle(fill: Theme.ink, text: .white, shade: Color(hex: 0x0B0F1A)))
                    .accessibilityIdentifier("receipt.camera")
            }
            PhotosPicker(selection: $photo, matching: .images) {
                Text("Choose a photo")
                    .font(.rascal(19, .heavy))
                    .frame(maxWidth: .infinity, minHeight: 60)
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(.white))
                    .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Theme.mintShade).offset(y: 5))
            }
            .accessibilityIdentifier("receipt.photo")

            Button("Type the total") { typing.toggle() }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.sunshine, shade: Theme.sunshineShade))
                .accessibilityIdentifier("receipt.type")

            if typing {
                HStack(spacing: 10) {
                    Text("$").font(.rascal(24))
                    TextField("41.80", text: $typed)
                        .keyboardType(.decimalPad)
                        .font(.rascal(24))
                        .accessibilityIdentifier("receipt.total")
                    Button("Done") { submitTyped() }
                        .font(.rascal(17, .heavy))
                        .accessibilityIdentifier("receipt.typed.done")
                }
                .padding(.horizontal, 16)
                .frame(height: 56)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(.white))
            }

            if stubbed {
                Button("Use a sample receipt") { useSample() }
                    .font(.rascal(15, .heavy))
                    .accessibilityIdentifier("receipt.sample")
            }
        }
    }

    private func submitTyped() {
        let cleaned = typed.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces)
        guard let total = Double(cleaned), total > 0 else {
            message = "That doesn't look like a total. Try something like 41.80."
            return
        }
        store.recordReceipt(total: total, parsed: nil)
        onDone()
    }

    private func read(_ images: [UIImage]) {
        reading = true
        message = nil
        Task {
            var text = ""
            for image in images { text += await ReceiptScanner.text(from: image) + "\n" }
            reading = false
            if store.processReceipt(text: text) != nil {
                onDone()
            } else {
                message = "I couldn't find the total on that one. Try again with the whole receipt in view, or type it."
            }
        }
    }

    private func useSample() {
        if store.processReceipt(text: Self.sampleReceipt) != nil { onDone() }
    }

    /// For UI tests and demos (-stub-receipt): the camera and photo library aren't available in CI.
    static let sampleReceipt = """
    KROGER
    123 MAIN ST
    ORG YEL ONION 3LB      2.49 F
    GARLIC HEAD            0.79 F
    LG EGGS 12CT           2.89 F
    GRN CABBAGE            2.49 F
    BLK BEANS 15OZ         1.19 F
    BLK BEANS 15OZ         1.19 F
    BLK BEANS 15OZ         1.19 F
    LONG GRAIN RICE 5LB    4.49 F
    CHKN THGH BNLS         7.40 F
    SMOKED SAUSAGE         3.99 F
    DICED TOMATOES         1.29 F
    DICED TOMATOES         1.29 F
    TORTILLA CHIPS         3.29 T
    TORTILLA CHIPS         3.29 T
    LIME                   0.50 F
    CARROTS 2LB            1.89 F
    RED LENTILS 1LB        1.99 F
    SOUR CREAM 16OZ        2.19 F
    CORN TORTILLAS 30CT    2.49 F
    SUBTOTAL              46.33
    TAX                    0.00
    TOTAL                 46.33
    VISA TEND             46.33
    """
}
