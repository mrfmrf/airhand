import SwiftUI
import UIKit
import UserNotifications

@main
struct AirhandApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) private var phase
    @State private var app = AppModel.shared

    var body: some Scene {
        WindowGroup {
            RootView(app: app)
                .preferredColorScheme(.dark)
                .accentColor(Theme.accent)
        }
        .onChange(of: phase) {
            app.setForeground(phase == .active)
            app.session?.setBackground(phase == .background)
            if phase == .active {
                app.hostLive = HostLive.load()
                app.updater.autoCheck()
            }
            if phase == .background, app.session != nil || !app.terminals.isEmpty {
                BackgroundTask.begin()
            } else if phase == .active {
                BackgroundTask.end()
            }
        }
    }
}

enum BackgroundTask {
    private static var id: UIBackgroundTaskIdentifier = .invalid

    static func begin() {
        guard id == .invalid else { return }
        id = UIApplication.shared.beginBackgroundTask(withName: "airhand-session") { end() }
    }

    static func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        Native.initialize()
        return true
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        // 菜单也跟着所在窗口的远程画面转。会话收回后不在 App 上留下方向锁�?        if let root = window?.rootViewController, let session = SessionPresenter.findSession(root), !session.isBeingDismissed {
            return session.supportedInterfaceOrientations
        }
        return UIDevice.current.userInterfaceIdiom == .phone ? .allButUpsideDown : .all
    }
}

struct RootView: View {
    @ObservedObject var app: AppModel

    var body: some View {
        TabView(selection: $app.tab) {
            ConnectView(app: app)
                .tabItem { Label(L.t("tab_connect"), systemImage: "display") }
                .tag(AppModel.Tab.connect)
            ShareView(app: app)
                .tabItem { Label(L.t("tab_share"), systemImage: "dot.radiowaves.left.and.right") }
                .tag(AppModel.Tab.share)
            SettingsView(app: app)
                .tabItem { Label(L.t("tab_settings"), systemImage: "gearshape") }
                .tag(AppModel.Tab.settings)
        }
        .toasts(app)
        .onOpenURL { url in app.open(url) }
        #if DEBUG
        .onAppear {
            switch UserDefaults.standard.string(forKey: "AirhandTab") {
            case "share": app.tab = .share
            case "settings": app.tab = .settings
            default: break
            }
            if UserDefaults.standard.bool(forKey: "AirhandHostSelfTest") { DebugHost.start() }
            if let code = UserDefaults.standard.string(forKey: "AirhandConnect") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    app.connect(code: code, pairing: UserDefaults.standard.string(forKey: "AirhandPairing"))
                }
            }
        }
        #endif
        .sheet(item: $app.pairingFor) { req in
            Group {
                if #available(iOS 16.0, *) {
                    PairingSheet(app: app, request: req)
                        .presentationDetents([.medium, .large])
                } else {
                    PairingSheet(app: app, request: req)
                }
            }
        }
    }
}