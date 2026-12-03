import SwiftUI
import ImageIO
import UIKit

/// An animated WebP (with transparency) decoded one frame at a time, so a clip costs almost no memory.
final class FramePlayer {
    private static var cache: [String: FramePlayer] = [:]

    static func named(_ name: String) -> FramePlayer? {
        if let hit = cache[name] { return hit }
        guard let p = FramePlayer(name: name) else { return nil }
        cache[name] = p
        return p
    }

    private let source: CGImageSource
    let count: Int
    private let starts: [Double]       // start time of each frame
    let duration: Double

    private init?(name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "webp"),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let n = CGImageSourceGetCount(src)
        guard n > 0 else { return nil }
        var starts: [Double] = []
        var t = 0.0
        for i in 0..<n {
            starts.append(t)
            let props = CGImageSourceCopyPropertiesAtIndex(src, i, nil) as? [CFString: Any]
            let webp = props?[kCGImagePropertyWebPDictionary] as? [CFString: Any]
            let delay = (webp?[kCGImagePropertyWebPUnclampedDelayTime] as? Double)
                ?? (webp?[kCGImagePropertyWebPDelayTime] as? Double) ?? 1.0 / 15.0
            t += max(0.02, delay)
        }
        source = src; count = n; self.starts = starts; duration = t
    }

    /// Which frame is showing `time` seconds in. Loops, or holds the last frame.
    func index(at time: Double, loops: Bool) -> Int {
        var t = time
        if loops { t = t.truncatingRemainder(dividingBy: duration) }
        else if t >= duration { return count - 1 }
        var lo = 0, hi = count - 1
        while lo < hi {                                   // last frame that started at or before t
            let mid = (lo + hi + 1) / 2
            if starts[mid] <= t { lo = mid } else { hi = mid - 1 }
        }
        return lo
    }

    func image(_ index: Int) -> UIImage? {
        let options = [kCGImageSourceShouldCacheImmediately: true] as CFDictionary
        guard let cg = CGImageSourceCreateImageAtIndex(source, max(0, min(count - 1, index)), options) else { return nil }
        return UIImage(cgImage: cg)
    }
}

/// Rascal, moving. Plays `intro` once (if given), then loops `loop`. Shows a still frame when the user has
/// Reduce Motion on, and in UI tests (`-still`), where an endless animation would stop the app looking idle.
struct RascalAnimation: View {
    let loop: String
    var intro: String? = nil
    var height: CGFloat = 200

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppSettings.self) private var settings: AppSettings?
    @State private var start = Date()

    private static let args = ProcessInfo.processInfo.arguments
    private var still: Bool { Self.args.contains("-still") || reduceMotion || (settings?.calmMode ?? false) }
    private var probe: Bool { Self.args.contains("-anim-probe") }

    var body: some View {
        Group {
            if let loopPlayer = FramePlayer.named(loop) {
                if still {
                    picture(loopPlayer.image(0))
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 15.0)) { context in
                        let (image, frameNumber) = currentFrame(at: context.date.timeIntervalSince(start), loop: loopPlayer)
                        picture(image)
                            .accessibilityElement()
                            .accessibilityIdentifier("rascal.anim")
                            .accessibilityValue(probe ? "frame \(frameNumber)" : "")
                            .accessibilityHidden(!probe)
                    }
                }
            } else {
                Image("RascalMaster").resizable().scaledToFit()        // the clip is missing: show the still
            }
        }
        .frame(height: height)
        .accessibilityHidden(!probe)
    }

    private func currentFrame(at t: Double, loop loopPlayer: FramePlayer) -> (UIImage?, Int) {
        if let intro, let introPlayer = FramePlayer.named(intro), t < introPlayer.duration {
            let i = introPlayer.index(at: t, loops: false)
            return (introPlayer.image(i), i)
        }
        let offset = (intro.flatMap { FramePlayer.named($0)?.duration }) ?? 0
        let i = loopPlayer.index(at: max(0, t - offset), loops: true)
        return (loopPlayer.image(i), i)
    }

    @ViewBuilder
    private func picture(_ image: UIImage?) -> some View {
        if let image {
            Image(uiImage: image).resizable().scaledToFit()
        } else {
            Image("RascalMaster").resizable().scaledToFit()
        }
    }
}
