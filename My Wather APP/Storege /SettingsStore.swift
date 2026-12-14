
import Foundation

enum TemperatureUnit: String {
    case celsius, fahrenheit

    var symbol: String {
        switch self {
        case .celsius: return "°C"
        case .fahrenheit: return "°F"
        }
    }
}

final class SettingsStore {
    private let defaults: UserDefaults
    private let key = "temperatureUnit"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var unit: TemperatureUnit {
        get { TemperatureUnit(rawValue: defaults.string(forKey: key) ?? "") ?? .celsius }
        set { defaults.set(newValue.rawValue, forKey: key) }
    }
}
