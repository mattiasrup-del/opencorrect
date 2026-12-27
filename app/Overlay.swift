import AppKit
import SwiftUI
import Combine

extension CheckGroup {
    var color: NSColor {
        switch self {
        case .spelling: return NSColor(srgbRed: 0.93, green: 0.27, blue: 0.27, alpha: 1)
        case .grammar: return NSColor(srgbRed: 0.23, green: 0.51, blue: 0.96, alpha: 1)
        case .words: return NSColor(srgbRed: 0.60, green: 0.36, blue: 0.95, alpha: 1)
        case .punctuation: return NSColor(srgbRed: 0.96, green: 0.62, blue: 0.04, alpha: 1)
        case .caps, .style: return NSColor(srgbRed: 0.08, green: 0.65, blue: 0.55, alpha: 1)
        }
    }
}

private func makePanel(clickThrough: Bool) -> NSPanel {
    let p = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
    p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
    p.level = .floating; p.ignoresMouseEvents = clickThrough
    p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
    p.hidesOnDeactivate = false; p.isReleasedWhenClosed = false; p.animationBehavior = .none
    return p
}

private final class LinesView: NSView {
    var lines: [(CGRect, NSColor)] = []
    override func draw(_ dirty: NSRect) {
        for (r, c) in lines {
            c.setFill()
            NSBezierPath(roundedRect: CGRect(x: r.minX, y: r.minY, width: r.width, height: 2), xRadius: 1, yRadius: 1).fill()
            c.withAlphaComponent(0.10).setFill()
            if r == hot { NSBezierPath(roundedRect: r, xRadius: 2, yRadius: 2).fill() }
        }
    }
    var hot: CGRect?
}

private final class BadgeView: NSView {
    var count = 0 { didSet { needsDisplay = true } }
    override func draw(_ dirty: NSRect) {
        (count == 0 ? NSColor(srgbRed: 0.13, green: 0.65, blue: 0.37, alpha: 1) : NSColor(srgbRed: 0.93, green: 0.27, blue: 0.27, alpha: 1)).setFill()
        NSBezierPath(ovalIn: bounds.insetBy(dx: 1, dy: 1)).fill()
        let s = NSAttributedString(string: count == 0 ? "✓" : count > 99 ? "99" : "\(count)", attributes: [.font: NSFont.systemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.white])
        let z = s.size()
        s.draw(at: CGPoint(x: bounds.midX - z.width / 2, y: bounds.midY - z.height / 2))
    }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { Overlay.shared.badgeClicked() }
}

/// Click-through underlines drawn over the other app, plus a small count badge.
final class Overlay {
    static let shared = Overlay()
    struct Mark { var rect: CGRect; var index: Int }
    private lazy var panel: NSPanel = { let p = makePanel(clickThrough: true); p.contentView = lines; return p }()
    private let lines = LinesView()
    private lazy var badgePanel: NSPanel = { let p = makePanel(clickThrough: false); p.contentView = badge; return p }()
    private let badge = BadgeView()
    private(set) var marks: [Mark] = []
    private(set) var slips: [Slip] = []
    private var mouse: Any?
    private var hover: Timer?
    private var hoverIndex: Int?

    func show(marks: [Mark], slips: [Slip], field: CGRect) {
        self.marks = marks; self.slips = slips
        let f = field.insetBy(dx: -2, dy: -3)
        panel.setFrame(f, display: false)
        lines.lines = marks.map { ($0.rect.offsetBy(dx: -f.minX, dy: -f.minY), slips[$0.index].group.color) }
        lines.hot = nil; lines.needsDisplay = true
        if marks.isEmpty { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
        badge.count = slips.count
        let d: CGFloat = 20
        badgePanel.setFrame(CGRect(x: f.maxX - d - 8, y: field.height < 34 ? field.midY - d / 2 : f.minY + 8, width: d, height: d), display: true)
        badgePanel.orderFrontRegardless()
        if marks.isEmpty, let m = mouse { NSEvent.removeMonitor(m); mouse = nil }
        if mouse == nil, !marks.isEmpty {
            mouse = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseUp]) { [weak self] e in
                if e.type == .leftMouseUp { self?.clicked() } else { self?.moved() }
            }
        }
    }

    func hide() {
        guard !marks.isEmpty || badgePanel.isVisible else { return }
        marks = []; slips = []
        panel.orderOut(nil); badgePanel.orderOut(nil)
        if let m = mouse { NSEvent.removeMonitor(m); mouse = nil }
        hover?.invalidate(); hoverIndex = nil
        if !Card.shared.pinned { Card.shared.close() }
    }

    private func heat(_ r: CGRect?) {
        let h = r?.offsetBy(dx: -panel.frame.minX, dy: -panel.frame.minY)
        if lines.hot != h { lines.hot = h; lines.needsDisplay = true }
    }
    private func clicked() {
        let p = NSEvent.mouseLocation
        if let hit = marks.first(where: { $0.rect.insetBy(dx: -1, dy: -3).contains(p) }), hit.index < slips.count {
            hover?.invalidate(); Card.shared.show(slips, at: hit.index, near: hit.rect, pinned: false)
        } else if Card.shared.pinned { Card.shared.close() }
    }
    private func moved() {
        let p = NSEvent.mouseLocation
        let hit = marks.first { $0.rect.insetBy(dx: -1, dy: -3).contains(p) }
        heat(hit?.rect)
        if let hit {
            guard hoverIndex != hit.index else { Card.shared.keep(); return }
            hoverIndex = hit.index
            hover?.invalidate()
            hover = Timer.scheduledTimer(withTimeInterval: 0.18, repeats: false) { [weak self] _ in
                guard let self, hit.index < self.slips.count else { return }
                Card.shared.show(self.slips, at: hit.index, near: hit.rect, pinned: false)
            }
        } else {
            hover?.invalidate(); hoverIndex = nil
            Card.shared.mouseAway(p)
        }
    }

    func badgeClicked() {
        if Card.shared.isOpen, Card.shared.pinned { Card.shared.close(); return }
        if slips.isEmpty { openPractice?() } else { openReview() }
    }
    var openPractice: (() -> Void)?
    /// Step through everything in order. Accepting one moves to the next.
    func openReview() { Card.shared.show(slips, at: 0, near: badgePanel.frame, pinned: true) }
}

final class CardModel: ObservableObject {
    @Published var slips: [Slip] = []
    @Published var index = 0
    var context: (Slip) -> (String, String) = { Watcher.shared.context(of: $0) }
    var slip: Slip? { slips.indices.contains(index) ? slips[index] : nil }
}

struct CardView: View {
    @ObservedObject var m: CardModel
    @State private var hot = false

    private func headline(_ s: Slip) -> String {
        switch s.group {
        case .spelling: return "Correct your spelling"
        case .grammar: return "Fix the grammar"
        case .words: return "Wrong word"
        case .punctuation: return "Fix the punctuation"
        case .caps: return "Fix the capitalization"
        case .style: return "Tighten this up"
        }
    }
    private func accept(_ s: Slip, _ f: String) {
        let review = Card.shared.pinned
        Card.shared.close(); Watcher.shared.apply(s, fix: f, review: review)
    }

    var body: some View {
        if let s = m.slip {
            let habit = HabitID.of(s, right: nil), times = Store.shared.count(habit: habit.key)
            let tint = Color(nsColor: s.group.color), (before, after) = m.context(s)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 6) {
                    Circle().fill(tint).frame(width: 8, height: 8)
                    Text(headline(s)).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                    if m.slips.count > 1 {
                        Button { m.index = (m.index + m.slips.count - 1) % m.slips.count } label: { Image(systemName: "chevron.left") }
                        Text("\(m.index + 1) of \(m.slips.count)").font(.system(size: 11)).monospacedDigit().foregroundStyle(.secondary)
                        Button { m.index = (m.index + 1) % m.slips.count } label: { Image(systemName: "chevron.right") }
                    }
                }.buttonStyle(.plain)
                // the fix, shown in the sentence. Click it to accept.
                if let f = s.fixes.first {
                    Button { accept(s, f) } label: {
                        (Text(before).foregroundColor(.secondary)
                         + Text(s.wrong).strikethrough().foregroundColor(.secondary) + Text(f.isEmpty ? "" : " ")
                         + Text(f).bold().foregroundColor(tint) + Text(after).foregroundColor(.secondary))
                            .font(.system(size: 14)).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(9)
                            .background(RoundedRectangle(cornerRadius: 7).fill(tint.opacity(hot ? 0.20 : 0.10)))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).onHover { hot = $0 }
                } else {
                    (Text(before) + Text(s.wrong).underline(color: tint).bold() + Text(after)).font(.system(size: 14)).fixedSize(horizontal: false, vertical: true)
                }
                if s.fixes.count > 1 {
                    HStack(spacing: 6) {
                        Text("or").font(.system(size: 11)).foregroundStyle(.secondary)
                        ForEach(Array(s.fixes.dropFirst().prefix(3).enumerated()), id: \.offset) { _, f in
                            Button { accept(s, f) } label: {
                                Text(f.isEmpty ? "remove it" : f).font(.system(size: 12, weight: .medium)).lineLimit(1)
                                    .padding(.horizontal, 8).padding(.vertical, 4).background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.08)))
                            }.buttonStyle(.plain)
                        }
                    }
                }
                let tip = lesson(for: s, habit: habit)
                if !tip.isEmpty { Text(tip.replacingOccurrences(of: "`", with: "\"")).font(.system(size: 12)).fixedSize(horizontal: false, vertical: true) }
                if times >= 2 {
                    Label("You've slipped on this \(times) times. It's in your practice.", systemImage: "repeat")
                        .font(.system(size: 11, weight: .medium)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
                }
                Divider()
                HStack(spacing: 12) {
                    Button("Dismiss") { Card.shared.close(); Watcher.shared.ignoreOnce(s) }
                    Button(s.isSpelling ? "Add to dictionary" : "Turn off this rule") { Card.shared.close(); Watcher.shared.ignoreAlways(s) }
                    Spacer()
                    if m.slips.count > 1 { Button("Accept all") { Card.shared.close(); Watcher.shared.applyAll() }.foregroundStyle(Color.accentColor) }
                }.buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            .padding(12).frame(width: 320, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .windowBackgroundColor)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.primary.opacity(0.12)))
        }
    }
}

private final class FirstMouseHost<V: View>: NSHostingView<V> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

final class Card {
    static let shared = Card()
    private let model = CardModel()
    private var anchor = CGRect.zero
    private(set) var pinned = false
    private var closing: Timer?
    private var sink: Any?
    private lazy var host = FirstMouseHost(rootView: CardView(m: model))
    private lazy var panel: NSPanel = {
        let p = makePanel(clickThrough: false); p.hasShadow = true; p.level = .popUpMenu
        p.contentView = host
        sink = model.$index.dropFirst().sink { [weak self] _ in DispatchQueue.main.async { self?.place() } }
        return p
    }()
    var isOpen: Bool { panel.isVisible }

    func show(_ slips: [Slip], at i: Int, near: CGRect, pinned: Bool) {
        closing?.invalidate(); closing = nil
        self.pinned = pinned; anchor = near
        _ = panel
        model.slips = slips; model.index = i
        place(); panel.orderFrontRegardless()
        DispatchQueue.main.async { self.place() }
    }
    private func place() {
        let z = host.fittingSize
        let screen = (NSScreen.screens.first { $0.frame.contains(CGPoint(x: anchor.midX, y: anchor.midY)) } ?? NSScreen.main)?.visibleFrame ?? .zero
        var o = CGPoint(x: anchor.minX - 6, y: anchor.minY - z.height - 6)
        if o.y < screen.minY { o.y = anchor.maxY + 6 }
        o.x = min(max(o.x, screen.minX + 6), screen.maxX - z.width - 6)
        panel.setFrame(CGRect(origin: o, size: z), display: true)
        panel.invalidateShadow()
    }
    func keep() { closing?.invalidate(); closing = nil }
    func mouseAway(_ p: CGPoint) {
        guard isOpen, !pinned else { return }
        if panel.frame.union(anchor).insetBy(dx: -8, dy: -8).contains(p) { keep(); return }
        if closing == nil { closing = Timer.scheduledTimer(withTimeInterval: 0.35, repeats: false) { [weak self] _ in self?.close() } }
    }
    func close() { closing?.invalidate(); closing = nil; pinned = false; if panel.isVisible { panel.orderOut(nil) } }
    func snapshotView(_ slips: [Slip]) -> NSView {
        model.context = { _ in ("It is better ", " before and I…") }
        model.slips = slips; model.index = 0; return host
    }
}
