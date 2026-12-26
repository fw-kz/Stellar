import UIKit

/// Finds out how the colour picker and the tab bar behave without Flutter.
final class ProbeRoot: UIViewController, UIColorPickerViewControllerDelegate, UITabBarControllerDelegate {
    private let mode: String
    private let start = Date()
    private var lines: [String] = []
    private var tabs: UITabBarController?
    private var picker: UIColorPickerViewController?

    init(mode: String) { self.mode = mode; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { nil }

    private func say(_ text: String) {
        lines.append(String(format: "%.2f ", Date().timeIntervalSince(start)) + text)
        let folder = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        try? lines.joined(separator: "\n").write(to: folder.appendingPathComponent("probe-\(mode).txt"), atomically: true, encoding: .utf8)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .darkGray
        if mode == "well" {
            let well = UIColorWell(frame: CGRect(x: 170, y: 400, width: 60, height: 60))
            well.addTarget(self, action: #selector(changed), for: .valueChanged)
            view.addSubview(well)
        } else {
            let button = UIButton(type: .system, primaryAction: UIAction(title: "Pick") { [weak self] _ in self?.pick() })
            button.frame = CGRect(x: 100, y: 400, width: 200, height: 60)
            view.addSubview(button)
        }
        if mode == "tabs" || mode == "relabel" { addTabs() }
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.look() }
        if mode == "relabel" { relabel() }
    }

    @objc private func changed() { say("well changed") }

    private func addTabs() {
        let tabs = UITabBarController()
        self.tabs = tabs
        tabs.delegate = self
        tabs.tabBarMinimizeBehavior = .onScrollDown
        tabs.view.backgroundColor = .clear
        addChild(tabs)
        tabs.view.frame = CGRect(x: 0, y: 700, width: view.bounds.width, height: view.bounds.height - 700)
        view.addSubview(tabs.view)
        tabs.didMove(toParent: self)
        fill(labels: true)
    }

    private func fill(labels: Bool) {
        say("setTabs begins, labels \(labels)")
        tabs?.setTabs((0..<3).map { i in
            UITab(title: labels ? "Tab \(i)" : "", image: UIImage(systemName: "star"), identifier: "\(i)") { _ in UIViewController() }
        }, animated: false)
        say("setTabs ends, selected \(tabs?.selectedTab?.identifier ?? "none")")
    }

    private func select(_ i: Int) {
        say("select \(i) begins")
        tabs?.selectedTab = tabs?.tabs[i]
        say("select \(i) ends, selected \(tabs?.selectedTab?.identifier ?? "none")")
    }

    private func relabel() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.select(2) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { self.fill(labels: false); self.select(2) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { self.fill(labels: true); self.select(2) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) {
            self.say("titles only")
            for tab in self.tabs?.tabs ?? [] { tab.title = "" }
            self.say("titles only done, selected \(self.tabs?.selectedTab?.identifier ?? "none")")
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { self.say("same again"); self.select(2) }
    }

    func tabBarController(_ controller: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
        say("shouldSelect \(tab.identifier), selected \(controller.selectedTab?.identifier ?? "none")")
        return true
    }

    func tabBarController(_ controller: UITabBarController, didSelectTab tab: UITab, previousTab: UITab?) {
        say("didSelect \(tab.identifier), previous \(previousTab?.identifier ?? "none")")
    }

    private func pick() {
        let picker = UIColorPickerViewController()
        picker.supportsAlpha = false
        picker.title = "Accent colour"
        picker.delegate = self
        self.picker = picker
        say("present")
        present(picker, animated: true) { self.say("present finished") }
        say("present called")
    }

    private func look() {
        guard let shown = presentedViewController else { return }
        let view = shown.viewIfLoaded
        say("presented \(type(of: shown)) window \(view?.window != nil) frame \(view?.frame ?? .zero) being \(shown.isBeingPresented) children \(shown.children.map { "\(type(of: $0))" })")
    }

    func colorPickerViewControllerDidFinish(_ picker: UIColorPickerViewController) { say("picker finished") }
    func colorPickerViewController(_ picker: UIColorPickerViewController, didSelect color: UIColor, continuously: Bool) { say("picked \(color)") }
}
