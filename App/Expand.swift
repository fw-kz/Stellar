import UIKit

/// Tries ways to bring a split tab bar back in one movement when the finger
/// turns back up, and writes down where the bar is in every frame.
final class ExpandRoot: UIViewController {
    private let mode: String
    private let fake = FakeFlutter()
    private let overlay = Passthrough()
    private let tabs = UITabBarController()
    private var pages: [Following] = []
    private var lines: [String] = []
    private var link: CADisplayLink?
    private var until = Date.distantPast
    private let start = CACurrentMediaTime()

    init(mode: String) { self.mode = mode; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { nil }

    private func say(_ text: String) {
        lines.append(String(format: "%.3f ", CACurrentMediaTime() - start) + text)
    }
    private func save() {
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent("expand-\(mode).txt"), atomically: true, encoding: .utf8)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        fake.frame = view.bounds
        view.addSubview(fake)
        overlay.frame = view.bounds
        view.addSubview(overlay)
        pages = (0..<4).map { _ in Following() }
        func image(_ n: String) -> UIImage? { UIImage(systemName: n) }
        tabs.tabs = [
            UITab(title: "Discover", image: image("sparkles.tv.fill"), identifier: "0") { [pages] _ in pages[0] },
            UITab(title: "Library", image: image("rectangle.stack.fill"), identifier: "1") { [pages] _ in pages[1] },
            UITab(title: "Settings", image: image("gearshape.fill"), identifier: "2") { [pages] _ in pages[2] },
            UISearchTab(title: "Search", image: image("magnifyingglass"), identifier: "3") { [pages] _ in pages[3] },
        ]
        tabs.tabBarMinimizeBehavior = .onScrollDown
        tabs.view.backgroundColor = .clear
        tabs.view.tintColor = .white
        addChild(tabs)
        tabs.view.frame = overlay.bounds
        overlay.addSubview(tabs.view)
        tabs.didMove(toParent: self)
        overlay.inspect = { hit in
            var v: UIView? = hit
            while let u = v { if u is UITabBar || u is UIControl { return true }; v = u.superview }
            return false
        }
        let page = pages[0]
        page.loadViewIfNeeded()
        fake.addGestureRecognizer(page.scroll.panGestureRecognizer)
        page.onTurnUp = { [weak self] in self?.turned() }
        page.onMove = { [weak self] in self?.watch(0.6) }
        link = CADisplayLink(target: self, selector: #selector(frame))
        link?.add(to: .main, forMode: .common)
        let label = UILabel(frame: CGRect(x: 20, y: 70, width: 300, height: 30))
        label.text = mode; label.textColor = .yellow; label.font = .boldSystemFont(ofSize: 22)
        view.addSubview(label)
    }

    private func watch(_ seconds: Double) { until = max(until, Date().addingTimeInterval(seconds)) }

    private func turned() {
        say("TURN UP"); watch(1.2)
        let tabs = self.tabs
        switch mode {
        case "expand-now":
            tabs.tabBarMinimizeBehavior = .never
            DispatchQueue.main.async { tabs.tabBarMinimizeBehavior = .onScrollDown }
        case "expand-spring":
            UIView.animate(springDuration: 0.4, bounce: 0.15) {
                tabs.tabBarMinimizeBehavior = .never
                tabs.view.setNeedsLayout()
                tabs.view.layoutIfNeeded()
            } completion: { _ in tabs.tabBarMinimizeBehavior = .onScrollDown }
        case "expand-springquick":
            UIView.animate(springDuration: 0.4, bounce: 0.15) {
                tabs.tabBarMinimizeBehavior = .never
                tabs.view.setNeedsLayout()
                tabs.view.layoutIfNeeded()
            }
            DispatchQueue.main.async { tabs.tabBarMinimizeBehavior = .onScrollDown }
        case "expand-late":
            tabs.tabBarMinimizeBehavior = .never
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { tabs.tabBarMinimizeBehavior = .onScrollDown }
        case "expand-top":
            let page = pages[0]
            page.quiet = true
            page.scroll.contentOffset.y = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { page.recentre() }
        default: break
        }
    }

    @objc private func frame() {
        guard Date() < until else { if !lines.isEmpty { save() }; return }
        var out = ""
        func walk(_ v: UIView, _ depth: Int) {
            guard depth < 7, !v.isHidden, v.alpha > 0.01 else { return }
            let name = String(describing: type(of: v))
            if name.contains("Platter") || name.contains("Glass") || name.contains("Lens") || name.contains("Button") || depth < 2 {
                let l = v.layer.presentation() ?? v.layer
                let f = l.convert(l.bounds, to: view.layer.presentation() ?? view.layer)
                out += String(format: " %@(%.0f,%.0f %.0fx%.0f)", String(name.prefix(26)), f.minX, f.minY, f.width, f.height)
            }
            for s in v.subviews { walk(s, depth + 1) }
        }
        walk(tabs.tabBar, 0)
        say(String(format: "y%.0f", pages[0].scroll.contentOffset.y - Following.middle) + out)
    }
}

final class Following: UIViewController, UIScrollViewDelegate {
    let scroll = UIScrollView()
    static let middle: CGFloat = 50_000
    var onTurnUp: () -> Void = {}
    var onMove: () -> Void = {}
    var quiet = false
    private var last: CGFloat = middle
    private var climbed: CGFloat = 0

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        scroll.frame = view.bounds
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsVerticalScrollIndicator = false
        scroll.contentSize = CGSize(width: 1, height: Self.middle * 2)
        scroll.contentOffset.y = Self.middle
        scroll.delegate = self
        scroll.topEdgeEffect.isHidden = true
        scroll.bottomEdgeEffect.isHidden = true
        let pan = scroll.panGestureRecognizer
        pan.cancelsTouchesInView = false
        pan.delaysTouchesBegan = false
        pan.delaysTouchesEnded = false
        view.addSubview(scroll)
        setContentScrollView(scroll, for: .bottom)
    }

    func recentre() { scroll.contentOffset.y = Self.middle; last = Self.middle; quiet = false }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        onMove()
        guard !quiet else { return }
        let y = scrollView.contentOffset.y
        defer { last = y }
        if y > last { climbed = 0; return }
        let before = climbed
        climbed += last - y
        if before <= 16, climbed > 16 { onTurnUp() }
    }
}
