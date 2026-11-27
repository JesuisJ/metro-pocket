import MetroPocketCore
import SwiftUI

/// Draws pixel cells as one path per ink, snapped to the device pixel grid so edges stay crisp
/// (no interpolation, no blurry scaling).
struct PixelCanvas: View {
    var cells: [MochiSprite.Cell]
    var originX: Int, originY: Int, gridW: Int, gridH: Int
    var colors: [MochiSprite.Ink: Color]
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        Canvas { ctx, size in
            // Cell size in points, rounded down to a whole number of device pixels.
            let raw = min(size.width / CGFloat(gridW), size.height / CGFloat(gridH))
            let cell = max(1 / displayScale, (raw * displayScale).rounded(.down) / displayScale)
            let ox = ((size.width - cell * CGFloat(gridW)) / 2 * displayScale).rounded() / displayScale
            let oy = ((size.height - cell * CGFloat(gridH)) / 2 * displayScale).rounded() / displayScale
            var paths: [MochiSprite.Ink: Path] = [:]
            for c in cells {
                let r = CGRect(x: ox + CGFloat(c.x - originX) * cell, y: oy + CGFloat(c.y - originY) * cell, width: cell, height: cell)
                paths[c.ink, default: Path()].addRect(r)
            }
            for ink in [MochiSprite.Ink.fill, .shade, .outline] {
                if let p = paths[ink], let col = colors[ink] { ctx.fill(p, with: .color(col)) }
            }
        }
    }
}

/// Mochi with its 2-frame animation. Respects the system "Reduce motion" setting (first frame only).
public struct MochiView: View {
    var state: MochiState
    var label: String
    var animated: Bool = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(state: MochiState, label: String, animated: Bool = true) {
        self.state = state
        self.label = label
        self.animated = animated
    }

    var colors: [MochiSprite.Ink: Color] {
        // Prototype: on the LCD the body is lcd-hi with lcd-2 shading, outline pixel primary.
        [.outline: Palette.pixelPrimary, .shade: Palette.lcdSecondary, .fill: Palette.lcdHighlight]
    }

    func canvas(frame: Int) -> some View {
        let vb = MochiSprite.viewBox
        return PixelCanvas(cells: MochiSprite.frames(state)[frame], originX: vb.minX, originY: vb.minY,
                           gridW: vb.width, gridH: vb.height, colors: colors)
            .aspectRatio(CGFloat(vb.width) / CGFloat(vb.height), contentMode: .fit)
    }

    public var body: some View {
        Group {
            if animated && !reduceMotion {
                TimelineView(.periodic(from: .distantPast, by: state.framePeriod / 2)) { ctx in
                    let half = state.framePeriod / 2
                    let frame = Int((ctx.date.timeIntervalSinceReferenceDate / half).rounded(.down)) % 2
                    canvas(frame: frame)
                }
            } else {
                canvas(frame: 0)
            }
        }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isImage)
    }
}

/// 7×7 pixel icon in the current foreground colour.
public struct PixelIcon: View {
    var name: String
    var size: CGFloat
    var color: Color

    public init(_ name: String, size: CGFloat = 20, color: Color = Palette.pixelPrimary) {
        self.name = name
        self.size = size
        self.color = color
    }

    static func cells(_ name: String) -> [MochiSprite.Cell] {
        var out: [MochiSprite.Cell] = []
        for (y, row) in (PixelIcons.grids[name] ?? []).enumerated() {
            for (x, ch) in row.enumerated() where ch == "#" { out.append(.init(x: x, y: y, ink: .outline)) }
        }
        return out
    }

    public var body: some View {
        PixelCanvas(cells: Self.cells(name), originX: 0, originY: 0, gridW: 7, gridH: 7, colors: [.outline: color])
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
