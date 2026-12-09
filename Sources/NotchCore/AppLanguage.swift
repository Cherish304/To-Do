import Foundation
import Observation

public enum InterfaceLanguage: String, CaseIterable, Identifiable {
    case system, english, chinese

    public var id: Self { self }

    @MainActor public var title: String {
        switch self {
        case .system: appText("System", "跟随系统")
        case .english: "English"
        case .chinese: "简体中文"
        }
    }
}

@MainActor
@Observable
public final class AppLanguage {
    public static let shared = AppLanguage()
    private static let key = "appearance.language"

    public var selection: InterfaceLanguage {
        didSet { UserDefaults.standard.set(selection.rawValue, forKey: Self.key) }
    }

    fileprivate var isChinese: Bool {
        switch selection {
        case .system: Locale.preferredLanguages.first?.hasPrefix("zh") == true
        case .english: false
        case .chinese: true
        }
    }

    public var locale: Locale {
        switch selection {
        case .system: Locale.preferredLanguages.first.map(Locale.init(identifier:)) ?? .current
        case .english: Locale(identifier: "en")
        case .chinese: Locale(identifier: "zh-Hans")
        }
    }

    private init() {
        selection =
            UserDefaults.standard.string(forKey: Self.key)
            .flatMap(InterfaceLanguage.init(rawValue:)) ?? .system
    }
}

@MainActor
public func appText(_ english: String, _ chinese: String) -> String {
    AppLanguage.shared.isChinese ? chinese : english
}
