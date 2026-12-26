import SwiftUI
import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool { true }
}

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: scene)
        let args = ProcessInfo.processInfo.arguments
        let mode = args.first { $0.hasPrefix("mode=") }.map { String($0.dropFirst(5)) } ?? "pan"
        switch mode {
        case "star": window.rootViewController = UIHostingController(rootView: StarScreen())
        case let m where m.hasPrefix("expand"): window.rootViewController = ExpandRoot(mode: m)
        case "plain", "tabs", "well", "relabel": window.rootViewController = ProbeRoot(mode: mode)
        default: window.rootViewController = LabRoot(mode: mode, labels: !args.contains("nolabels"))
        }
        window.overrideUserInterfaceStyle = .dark
        window.makeKeyAndVisible()
        self.window = window
    }
}

/// Stands in for Flutter: it scrolls its own content from raw touches.
final class FakeFlutter: UIView {
    let content = UIView()
    var offset: CGFloat = 0
    var onMove: ((CGFloat) -> Void)?
    var onTap: (() -> Void)?
    private var moved: CGFloat = 0
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        let colours: [UIColor] = [.systemRed, .systemTeal, .systemOrange, .systemGreen, .systemPurple, .systemYellow, .systemBlue, .systemPink]
        for row in 0..<40 {
            let title = UILabel(frame: CGRect(x: 20, y: CGFloat(row) * 216 + 60, width: 300, height: 28))
            title.text = "Row \(row)"
            title.font = .systemFont(ofSize: 22, weight: .bold)
            title.textColor = .white
            content.addSubview(title)
            for i in 0..<4 {
                let tile = UIView(frame: CGRect(x: 20 + CGFloat(i) * 112, y: CGFloat(row) * 216 + 100, width: 100, height: 150))
                tile.backgroundColor = colours[(row * 3 + i) % colours.count]
                tile.layer.cornerRadius = 13
                let word = UILabel(frame: tile.bounds)
                word.text = "Show\n\(row).\(i)"
                word.numberOfLines = 2
                word.textAlignment = .center
                word.textColor = .white
                word.font = .systemFont(ofSize: 24, weight: .heavy)
                tile.addSubview(word)
                content.addSubview(tile)
            }
        }
        addSubview(content)
    }
    required init?(coder: NSCoder) { nil }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { moved = 0 }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        let d = t.previousLocation(in: self).y - t.location(in: self).y
        moved += abs(d)
        offset = max(0, offset + d)
        content.frame.origin.y = -offset
        onMove?(d)
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { if moved < 4 { onTap?() } }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { onMove?(.nan) }
}

final class EdgeScrollView: UIScrollView {
    override var backgroundColor: UIColor? {
        get { .black }
        set { super.backgroundColor = .clear }
    }
}

final class TabContent: UIViewController {
    let scroll = EdgeScrollView()
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        scroll.frame = view.bounds
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsVerticalScrollIndicator = false
        scroll.contentSize = CGSize(width: view.bounds.width, height: 40000)
        scroll.contentOffset = CGPoint(x: 0, y: 15000)
        view.addSubview(scroll)
        setContentScrollView(scroll, for: .bottom)
        setContentScrollView(scroll, for: .top)
        scroll.bottomEdgeEffect.style = .soft
        scroll.topEdgeEffect.isHidden = true
    }
}

final class Passthrough: UIView {
    var inspect: ((UIView) -> Bool)?
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let hit = super.hitTest(point, with: event) else { return nil }
        return inspect?(hit) == true ? hit : nil
    }
}

final class LabRoot: UIViewController, UITabBarControllerDelegate {
    let mode: String
    let labels: Bool
    let fake = FakeFlutter()
    let overlay = Passthrough()
    let tabs = UITabBarController()
    let log = UILabel()
    var lines: [String] = []
    var pages: [TabContent] = []

    init(mode: String, labels: Bool) { self.mode = mode; self.labels = labels; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { nil }

    func say(_ s: String) {
        lines.append(s)
        log.text = lines.suffix(7).joined(separator: "\n")
        write("log-\(mode).txt", lines.joined(separator: "\n"))
    }
    func write(_ name: String, _ text: String) {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? text.write(to: docs.appendingPathComponent(name), atomically: true, encoding: .utf8)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        fake.frame = view.bounds
        view.addSubview(fake)
        overlay.frame = view.bounds
        overlay.backgroundColor = .clear
        view.addSubview(overlay)
        for _ in 0..<4 { pages.append(TabContent()) }
        func image(_ n: String) -> UIImage? { UIImage(systemName: n) }
        tabs.tabs = [
            UITab(title: labels ? "Discover" : "", image: image("sparkles.tv.fill"), identifier: "0") { [pages] _ in pages[0] },
            UITab(title: labels ? "Library" : "", image: image("rectangle.stack.fill"), identifier: "1") { [pages] _ in pages[1] },
            UITab(title: labels ? "Settings" : "", image: image("gearshape.fill"), identifier: "2") { [pages] _ in pages[2] },
            UISearchTab(title: labels ? "Search" : "", image: image("magnifyingglass"), identifier: "3") { [pages] _ in pages[3] },
        ]
        tabs.tabBarMinimizeBehavior = .onScrollDown
        tabs.delegate = self
        tabs.view.backgroundColor = .clear
        tabs.view.tintColor = .white
        addChild(tabs)
        tabs.view.frame = overlay.bounds
        tabs.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.addSubview(tabs.view)
        tabs.didMove(toParent: self)
        overlay.inspect = { [weak self] hit in
            guard let self else { return false }
            var v: UIView? = hit
            while let u = v {
                if u is UITabBar || u is UIControl { return true }
                if u === self.tabs.view { break }
                v = u.superview
            }
            let name = String(describing: type(of: hit))
            return name.contains("TabBar") || name.contains("Search")
        }
        log.frame = CGRect(x: 150, y: 60, width: 270, height: 150)
        log.numberOfLines = 0
        log.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        log.textColor = .yellow
        log.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        log.isUserInteractionEnabled = false
        view.addSubview(log)
        say("mode \(mode)")
        fake.onTap = { [weak self] in self?.say("content tap") }
        if mode == "pan" { adopt(pages[0]) }
        fake.onMove = { [weak self] d in
            guard let self else { return }
            if d.isNaN { self.say("touch cancelled"); return }
            if self.mode == "program", let page = self.tabs.selectedViewController as? TabContent { page.scroll.contentOffset.y += d }
        }
        for t in [3.0, 9.0, 16.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in
                guard let self else { return }
                let d = self.tabs.view.perform(Selector(("recursiveDescription")))?.takeUnretainedValue()
                self.write("tree-\(self.mode)-\(Int(t)).txt", "\(d ?? "none" as NSString)\nbar \(self.tabs.tabBar.frame) safe \(self.tabs.view.safeAreaInsets) page \(String(describing: (self.tabs.selectedViewController as? TabContent)?.view.safeAreaInsets))")
            }
        }
    }

    func adopt(_ page: TabContent) {
        page.loadViewIfNeeded()
        let pan = page.scroll.panGestureRecognizer
        pan.cancelsTouchesInView = false
        pan.delaysTouchesBegan = false
        pan.delaysTouchesEnded = false
        fake.addGestureRecognizer(pan)
    }

    func tabBarController(_ c: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        say("should \(tab.identifier)")
        return tab.identifier != "3"
    }
    func tabBarController(_ c: UITabBarController, didSelectTab tab: UITab, previousTab: UITab?) {
        say("did \(tab.identifier)")
        if mode == "pan", let i = Int(tab.identifier) { adopt(pages[i]) }
    }
}

struct StarScreen: View {
    let grounds: [[Color]] = [
        [Color(red: 0.47, green: 0.40, blue: 0.30), Color(red: 0.24, green: 0.20, blue: 0.16)],
        [Color(red: 0.21, green: 0.31, blue: 0.56), Color(red: 0.07, green: 0.11, blue: 0.20)],
        [.black, .black],
        [Color(red: 0.93, green: 0.80, blue: 0.68), Color(red: 0.78, green: 0.62, blue: 0.48)],
    ]
    func logo(_ size: CGFloat, _ glass: Glass) -> some View {
        ZStack {
            Circle().fill(.white).frame(width: size * 0.6094, height: size * 0.6094).position(x: size * 0.6372, y: size * 0.6116)
            Color.clear.frame(width: size, height: size).glassEffect(glass, in: StarShape())
        }
        .frame(width: size, height: size)
    }
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<grounds.count, id: \.self) { i in
                HStack(spacing: 16) {
                    logo(48, .clear)
                    logo(48, .regular)
                    logo(120, .clear)
                    logo(120, .regular)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(LinearGradient(colors: grounds[i], startPoint: .top, endPoint: .bottom))
            }
        }
        .ignoresSafeArea()
    }
}
