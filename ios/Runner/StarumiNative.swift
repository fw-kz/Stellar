import Flutter
import UIKit
import UserNotifications

/// The parts of the app only iOS itself can draw: SF Symbols, the system tab
/// bar and colour picker, and episode alerts.
final class StarumiNative: NSObject {
    static let shared = StarumiNative()
    private var tabBar: AnyObject?
    private var colourResult: FlutterResult?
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
            DispatchQueue.global(qos: .userInitiated).async {
                let drawn = Self.render(Array(Set(names)), size: size, scale: scale)
                DispatchQueue.main.async { result(drawn) }
            }
        }

        let bar = FlutterMethodChannel(name: "starumi/tabbar", binaryMessenger: messenger)
        bar.setMethodCallHandler { [weak self] call, result in
            self?.handleTabBar(call, channel: bar)
            result(nil)
        }

        let system = FlutterMethodChannel(name: "starumi/system", binaryMessenger: messenger)
        system.setMethodCallHandler { [weak self] call, result in
            switch call.method {
            case "pickColour": self?.pickColour(call.arguments as? Int, result: result)
            case "allowAlerts": Self.allowAlerts(result)
            case "scheduleAlerts": Self.schedule(call.arguments as? [[String: Any]] ?? [], result: result)
            default: result(FlutterMethodNotImplemented)
            }
        }
        channels = [symbols, bar, system]
    }

    // MARK: Symbols

    private static func render(_ names: [String], size: Double, scale: Double) -> [String: FlutterStandardTypedData] {
        let look = UIImage.SymbolConfiguration(pointSize: size, weight: .regular, scale: .medium)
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

    // MARK: Colour picker

    private func pickColour(_ current: Int?, result: @escaping FlutterResult) {
        guard let root, colourResult == nil else { return result(nil) }
        let picker = UIColorPickerViewController()
        picker.supportsAlpha = false
        picker.title = "Accent colour"
        if let current { picker.selectedColor = UIColor(argb: current) }
        picker.delegate = self
        colourResult = result
        root.present(picker, animated: true)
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

extension StarumiNative: UIColorPickerViewControllerDelegate {
    func colorPickerViewControllerDidFinish(_ picker: UIColorPickerViewController) {
        colourResult?(picker.selectedColor.argb)
        colourResult = nil
    }
}

private extension UIColor {
    convenience init(argb: Int) {
        self.init(red: CGFloat((argb >> 16) & 0xFF) / 255,
                  green: CGFloat((argb >> 8) & 0xFF) / 255,
                  blue: CGFloat(argb & 0xFF) / 255, alpha: 1)
    }

    var argb: Int {
        let plain = cgColor.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)
        let parts = (plain?.components ?? [1, 1, 1]).map { Int((min(max($0, 0), 1) * 255).rounded()) }
        guard parts.count >= 3 else { return 0xFF << 24 | parts[0] << 16 | parts[0] << 8 | parts[0] }
        return 0xFF << 24 | parts[0] << 16 | parts[1] << 8 | parts[2]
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
    private var showsLabels: Bool?
    private var visible = false
    private static let search = "search"

    init(host: UIViewController, channel: FlutterMethodChannel) {
        self.host = host
        self.channel = channel
        super.init()
        layer.frame = host.view.bounds
        layer.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        layer.bar = tabs
        layer.isHidden = true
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
        if showsLabels != labels || pages.isEmpty {
            build(items, labels: labels)
            showsLabels = labels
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

    private func build(_ items: [[String: String]], labels: Bool) {
        pages = (0...items.count).map { _ in FollowingPage() }
        func picture(_ symbol: String, _ title: String) -> UIImage? {
            let image = UIImage(systemName: symbol)
            image?.accessibilityLabel = title
            return image
        }
        var all: [UITab] = items.enumerated().map { i, item in
            let title = item["title"] ?? ""
            return UITab(title: labels ? title : "", image: picture(item["symbol"] ?? "circle", title),
                         identifier: "\(i)") { [pages] _ in pages[i] }
        }
        all.append(UISearchTab(title: labels ? "Search" : "", image: picture("magnifyingglass", "Search"),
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
        if value {
            expand()
            layer.isHidden = false
        }
        let away = CGAffineTransform(translationX: 0, y: 130)
        if value { tabs.view.transform = away }
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.3, delay: 0,
                       options: [.curveEaseOut, .beginFromCurrentState]) {
            self.tabs.view.transform = value ? .identity : away
        } completion: { _ in
            if !self.visible { self.layer.isHidden = true }
        }
    }

    func expand() {
        tabs.tabBarMinimizeBehavior = .never
        DispatchQueue.main.async { self.tabs.tabBarMinimizeBehavior = .onScrollDown }
    }

    func tabBarController(_ controller: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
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
        guard tab.identifier != previousTab?.identifier, let index = Int(tab.identifier) else { return }
        follow()
        channel.invokeMethod("select", arguments: index)
    }
}

/// An empty page that scrolls along with the Flutter one.
@available(iOS 26.0, *)
private final class FollowingPage: UIViewController, UIScrollViewDelegate {
    let scroll = UIScrollView()
    private static let middle: CGFloat = 50_000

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

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        if abs(scrollView.contentOffset.y - Self.middle) > Self.middle * 0.7 {
            scrollView.contentOffset.y = Self.middle
        }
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
