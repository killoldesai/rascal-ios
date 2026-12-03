import SwiftUI
import UIKit
import Vision
import VisionKit

/// Reads receipt text from a photo, on the phone. Nothing is uploaded.
enum ReceiptScanner {
    /// The text of an image, one string per printed row (description and price on the same row are joined).
    static func text(from image: UIImage) async -> String {
        guard let cg = image.cgImage else { return "" }
        return await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = false          // prices and store abbreviations must not be "corrected"
            do { try VNImageRequestHandler(cgImage: cg, options: [:]).perform([request]) } catch { return "" }
            let found = request.results ?? []
            // Group into rows by vertical position, then read each row left to right.
            let sorted = found.sorted { $0.boundingBox.midY > $1.boundingBox.midY }
            var rows: [[VNRecognizedTextObservation]] = []
            for obs in sorted {
                if let last = rows.last?.first, abs(last.boundingBox.midY - obs.boundingBox.midY) < 0.012 {
                    rows[rows.count - 1].append(obs)
                } else {
                    rows.append([obs])
                }
            }
            return rows.map { row in
                row.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: "   ")
            }.joined(separator: "\n")
        }.value
    }
}

/// The system document scanner (camera), for real phones.
struct ReceiptCamera: UIViewControllerRepresentable {
    var onScan: ([UIImage]) -> Void
    var onCancel: () -> Void

    static var isSupported: Bool { VNDocumentCameraViewController.isSupported }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController()
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: ReceiptCamera
        init(_ parent: ReceiptCamera) { self.parent = parent }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            parent.onScan((0..<scan.pageCount).map { scan.imageOfPage(at: $0) })
        }
        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { parent.onCancel() }
        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) { parent.onCancel() }
    }
}
