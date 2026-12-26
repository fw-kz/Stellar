import Flutter
import UIKit
import UserNotifications

/// The parts of the app that belong to iOS itself: SF Symbols, the system tab
/// bar and episode alerts.
final class StarumiNative: NSObject {
    static let shared = StarumiNative()
    private var tabBar: AnyObject?
    private var channels: [FlutterMethodChannel] = []

    private var root: UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows = scenes.flatMap(\.windows)
        return (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController
    }

    func register(messenger: FlutterBinaryMessenger) {
        let symbols = FlutterMethodChannel(name: "starumi/symbols", binaryMessenger: messenger)
        symbols.setMethodCallHandler { call, result in
            guard call.method == "render",
                  let args = call.arguments as? [String: Any],
                  let names = args["names"] as? [String] else {
                return result(FlutterMethodNotImplemented)
            }
            let size = args["size"] as? Double ?? 34
            let scale = args["scale"] as? Double ?? 3
            let onButton = args["onButton"] as? Bool ?? false
            DispatchQueue.global(qos: .userInitiated).async {
                let drawn = Self.render(Array(Set(names)), size: size, scale: scale, onButton: onButton)
                DispatchQueue.main.async { result(drawn) }
            }
        }

        let bar = FlutterMethodChannel(name: "starumi/tabbar", binaryMessenger: messenger)
        bar.setMethodCallHandler { [weak self] call, result in
            self?.handleTabBar(call, channel: bar)
            result(nil)
        }

        let system = FlutterMethodChannel(name: "starumi/system", binaryMessenger: messenger)
        system.setMethodCallHandler { call, result in
            switch call.method {
            case "allowAlerts": Self.allowAlerts(result)
            case "scheduleAlerts": Self.schedule(call.arguments as? [[String: Any]] ?? [], result: result)
            default: result(FlutterMethodNotImplemented)
            }
        }
        channels = [symbols, bar, system]
    }

    // MARK: Symbols

    /// `onButton` draws them the way the system does on its round glass buttons.
    private static func render(_ names: [String], size: Double, scale: Double,
                               onButton: Bool) -> [String: FlutterStandardTypedData] {
        let look = UIImage.SymbolConfiguration(pointSize: size, weight: onButton ? .semibold : .regular,
                                               scale: onButton ? .large : .medium)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        var drawn: [String: FlutterStandardTypedData] = [:]
        for name in names {
            guard let symbol = UIImage(systemName: name, withConfiguration: look)?
                .withTintColor(.white, renderingMode: .alwaysOriginal) else { continue }
            let png = UIGraphicsImageRenderer(size: symbol.size, format: format).pngData { _ in
                symbol.draw(at: .zero)
            }
            drawn[name] = FlutterStandardTypedData(bytes: png)
        }
        return drawn
    }

    // MARK: Tab bar

    private func handleTabBar(_ call: FlutterMethodCall, channel: FlutterMethodChannel) {
        guard #available(iOS 26.0, *) else { return }
        switch call.method {
        case "update":
            guard let state = call.arguments as? [String: Any] else { return }
            if tabBar == nil, let host = root {
                tabBar = FloatingTabBar(host: host, channel: channel)
            }
            (tabBar as? FloatingTabBar)?.update(state)
        case "expand":
            (tabBar as? FloatingTabBar)?.expand()
        default: break
        }
    }

    // MARK: Episode alerts

    private static func allowAlerts(_ result: @escaping FlutterResult) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { allowed, _ in
            DispatchQueue.main.async { result(allowed) }
        }
    }

    /// Replaces every waiting alert with `items`: id, title, body and a time
    /// in seconds since 1970.
    private static func schedule(_ items: [[String: Any]], result: @escaping FlutterResult) {
        let centre = UNUserNotificationCenter.current()
        centre.removeAllPendingNotificationRequests()
        for item in items {
            guard let id = item["id"] as? String,
                  let time = item["time"] as? Int else { continue }
            let wait = Date(timeIntervalSince1970: TimeInterval(time)).timeIntervalSinceNow
            guard wait > 1 else { continue }
            let content = UNMutableNotificationContent()
            content.title = item["title"] as? String ?? ""
            content.body = item["body"] as? String ?? ""
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: wait, repeats: false)
            centre.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
        result(nil)
    }
}

private extension UIColor {
    convenience init(argb: Int) {
        self.init(red: CGFloat((argb >> 16) & 0xFF) / 255,
                  green: CGFloat((argb >> 8) & 0xFF) / 255,
                  blue: CGFloat(argb & 0xFF) / 255, alpha: 1)
    }
}

/// Apple's own tab bar over the Flutter view. It splits into two circles while
/// scrolling down because each tab holds an empty scroll view whose pan
/// gesture is attached to the Flutter view, so it follows the same finger.
@available(iOS 26.0, *)
private final class FloatingTabBar: NSObject, UITabBarControllerDelegate {
    private let channel: FlutterMethodChannel
    private weak var host: UIViewController?
    private let layer = PassthroughView()
    private let tabs = UITabBarController()
    private var pages: [FollowingPage] = []
    private var visible = false

    /// The tab the app is on. iOS reports changes made by `update` just like
    /// taps, so only a move to another tab is passed on.
    private var current = 0
    private var updating = false
    private static let search = "search"

    init(host: UIViewController, channel: FlutterMethodChannel) {
        self.host = host
        self.channel = channel
        super.init()
        layer.frame = host.view.bounds
        layer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        layer.bar = tabs
        layer.isHidden = true
        // Flutter puts its own views on top again whenever a page with system
        // buttons comes or goes, which would cover the bar for a moment.
        layer.layer.zPosition = 1
        tabs.delegate = self
        tabs.tabBarMinimizeBehavior = .onScrollDown
        tabs.view.backgroundColor = .clear
        host.addChild(tabs)
        tabs.view.frame = layer.bounds
        tabs.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        layer.addSubview(tabs.view)
        host.view.addSubview(layer)
        tabs.didMove(toParent: host)
    }

    func update(_ state: [String: Any]) {
        let items = state["tabs"] as? [[String: String]] ?? []
        let labels = state["labels"] as? Bool ?? true
        let index = state["index"] as? Int ?? 0
        updating = true
        defer { updating = false }
        current = index
        if pages.isEmpty { build(items) }
        for (tab, title) in zip(tabs.tabs, items.map { $0["title"] ?? "" } + ["Search"]) {
            let shown = labels ? title : ""
            if tab.title != shown { tab.title = shown }
        }
        tabs.overrideUserInterfaceStyle = (state["dark"] as? Bool ?? true) ? .dark : .light
        let accent = (state["accent"] as? Int).map { UIColor(argb: $0) }
        tabs.view.tintColor = accent ?? .label
        tabs.tabBar.tintColor = accent ?? .label
        tint(accent)
        if index < items.count, tabs.selectedTab?.identifier != "\(index)" {
            tabs.selectedTab = tabs.tabs[index]
        }
        follow()
        show(state["visible"] as? Bool ?? false)
        host?.view.bringSubviewToFront(layer)
    }

    /// A soft wash of the accent inside the glass.
    private func tint(_ accent: UIColor?) {
        let look = UITabBarAppearance()
        look.configureWithDefaultBackground()
        look.backgroundColor = accent?.withAlphaComponent(0.14)
        tabs.tabBar.standardAppearance = look
        tabs.tabBar.scrollEdgeAppearance = look
    }

    private func build(_ items: [[String: String]]) {
        pages = (0...items.count).map { _ in FollowingPage() }
        for page in pages { page.onTurnUp = { [weak self] in self?.expand() } }
        func picture(_ symbol: String, _ title: String) -> UIImage? {
            let image = UIImage(systemName: symbol)
            image?.accessibilityLabel = title
            return image
        }
        var all: [UITab] = items.enumerated().map { i, item in
            let title = item["title"] ?? ""
            return UITab(title: title, image: picture(item["symbol"] ?? "circle", title),
                         identifier: "\(i)") { [pages] _ in pages[i] }
        }
        all.append(UISearchTab(title: "Search", image: picture("magnifyingglass", "Search"),
                               identifier: Self.search) { [pages] _ in pages[items.count] })
        tabs.setTabs(all, animated: false)
    }

    /// Lets the current tab's scroll view feel drags on the Flutter view.
    private func follow() {
        guard let flutter = host?.view, let page = tabs.selectedViewController as? FollowingPage else { return }
        page.loadViewIfNeeded()
        for other in pages where other !== page && other.isViewLoaded {
            other.scroll.panGestureRecognizer.isEnabled = false
        }
        let pan = page.scroll.panGestureRecognizer
        pan.isEnabled = visible
        if pan.view !== flutter { flutter.addGestureRecognizer(pan) }
    }

    private func show(_ value: Bool) {
        guard value != visible else { return }
        visible = value
        follow()
        layer.layer.removeAllAnimations()
        let away = CGAffineTransform(translationX: 0, y: 130)
        if value {
            // A split bar jumps back whole here, which nobody sees yet.
            tabs.tabBarMinimizeBehavior = .never
            DispatchQueue.main.async { self.tabs.tabBarMinimizeBehavior = .onScrollDown }
            layer.isHidden = false
            tabs.view.transform = away
        }
        let move = { self.tabs.view.transform = value ? .identity : away }
        let done = { (_: Bool) in
            if !self.visible { self.layer.isHidden = true }
        }
        if UIAccessibility.isReduceMotionEnabled {
            move()
            done(true)
        } else {
            UIView.animate(springDuration: 0.36, bounce: 0, options: .beginFromCurrentState,
                           animations: move, completion: done)
        }
    }

    /// Makes a split bar whole again, in Apple's own movement.
    func expand() {
        (tabs.selectedViewController as? FollowingPage)?.visitTop()
    }

    func tabBarController(_ controller: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        guard !updating else { return true }
        if tab.identifier == Self.search {
            channel.invokeMethod("search", arguments: nil)
            return false
        }
        // Tapping the current tab again goes back to its first page.
        if tab.identifier == controller.selectedTab?.identifier, let index = Int(tab.identifier) {
            channel.invokeMethod("select", arguments: index)
        }
        return true
    }

    func tabBarController(_ controller: UITabBarController, didSelectTab tab: UITab, previousTab: UITab?) {
        guard !updating, previousTab != nil, let index = Int(tab.identifier), index != current else { return }
        current = index
        follow()
        channel.invokeMethod("select", arguments: index)
    }
}

/// An empty page that scrolls along with the Flutter one.
@available(iOS 26.0, *)
private final class FollowingPage: UIViewController, UIScrollViewDelegate {
    let scroll = UIScrollView()

    /// Called when the page turns back up after going down.
    var onTurnUp: () -> Void = {}
    private static let middle: CGFloat = 50_000
    private static let turn: CGFloat = 14
    private var last = FollowingPage.middle
    private var climbed: CGFloat = 0
    private var wentDown = false
    private var visiting = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        scroll.frame = view.bounds
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scroll.backgroundColor = .clear
        scroll.contentInsetAdjustmentBehavior = .never
        scroll.showsVerticalScrollIndicator = false
        scroll.showsHorizontalScrollIndicator = false
        scroll.scrollsToTop = false
        scroll.isDirectionalLockEnabled = true
        scroll.contentSize = CGSize(width: 1, height: Self.middle * 2)
        scroll.contentOffset.y = Self.middle
        scroll.delegate = self
        // Flutter draws its own soft edges.
        scroll.topEdgeEffect.isHidden = true
        scroll.bottomEdgeEffect.isHidden = true
        let pan = scroll.panGestureRecognizer
        pan.cancelsTouchesInView = false
        pan.delaysTouchesBegan = false
        pan.delaysTouchesEnded = false
        view.addSubview(scroll)
        setContentScrollView(scroll, for: .bottom)
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        guard !visiting else { return }
        let y = scrollView.contentOffset.y
        defer { last = y }
        if y > last {
            wentDown = true
            climbed = 0
        } else if wentDown {
            climbed += last - y
            if climbed > Self.turn { onTurnUp() }
        }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        if abs(scrollView.contentOffset.y - Self.middle) > Self.middle * 0.7 { recentre() }
    }

    /// iOS only brings a split bar back at the top of a page, so this one goes
    /// there for a moment. Changing the bar's behaviour instead makes it jump.
    func visitTop() {
        guard isViewLoaded, !visiting else { return }
        visiting = true
        scroll.contentOffset.y = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            self.visiting = false
            self.recentre()
        }
    }

    private func recentre() {
        last = Self.middle
        climbed = 0
        wentDown = false
        scroll.contentOffset.y = Self.middle
    }
}

/// Only the bar itself takes touches; everything else reaches Flutter.
private final class PassthroughView: UIView {
    weak var bar: UITabBarController?

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard !isHidden, let hit = super.hitTest(point, with: event), let bar else { return nil }
        var view: UIView? = hit
        while let current = view, current !== bar.view {
            if current is UITabBar || current is UIControl { return hit }
            view = current.superview
        }
        return String(describing: type(of: hit)).contains("TabBar") ? hit : nil
    }
}
