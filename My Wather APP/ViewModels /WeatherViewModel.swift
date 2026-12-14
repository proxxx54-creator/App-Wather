import Foundation

struct CurrentWeatherDisplay {
    let cityName: String
    let temperature: String
    let description: String
    let iconName: String
    let feelsLike: String
    let humidity: String
    let wind: String
    let isDay: Bool
}

struct HourlyItem {
    let time: String
    let iconName: String
    let temperature: String
}

struct DailyForecastItem {
    let weekday: String
    let iconName: String
    let minTemp: String
    let maxTemp: String
}

@MainActor
final class WeatherViewModel {

    enum State {
        case idle
        case loading
        case loaded
        case error(String)
    }

    // MARK: - Выход для ViewController
    private(set) var state: State = .idle {
        didSet { onStateChange?(state) }
    }
    var onStateChange: ((State) -> Void)?

    private(set) var current: CurrentWeatherDisplay?
    private(set) var hourly: [HourlyItem] = []
    private(set) var daily: [DailyForecastItem] = []
    private(set) var isFavorite = false
    private(set) var unit: TemperatureUnit

    var favoriteCities: [City] { favorites.cities }

    // MARK: - Зависимости
    private let service: WeatherServiceProtocol
    private let location: LocationServiceProtocol
    private let favorites: FavoritesStore
    private let settings: SettingsStore

    private var loadTask: Task<Void, Never>?
    private var lastOperation: (() async throws -> City)?
    private var lastCity: City?
    private var lastResponse: ForecastResponse?

    private let dayParser: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        f.locale = Locale(identifier: "ru_RU")
        return f
    }()

    private let weekdayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        f.locale = Locale(identifier: "ru_RU")
        return f
    }()

    init(service: WeatherServiceProtocol,
         location: LocationServiceProtocol = LocationService(),
         favorites: FavoritesStore = FavoritesStore(),
         settings: SettingsStore = SettingsStore()) {
        self.service = service
        self.location = location
        self.favorites = favorites
        self.settings = settings
        self.unit = settings.unit
    }

    // MARK: - Действия пользователя

    func search(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        load { [service] in try await service.searchCity(trimmed) }
    }

    func load(city: City) {
        load { city }
    }

    func loadCurrentLocation() {
        load { [location] in try await location.requestCity() }
    }

    func retry() {
        if let operation = lastOperation { load(operation) }
    }

    func toggleUnits() {
        unit = unit == .celsius ? .fahrenheit : .celsius
        settings.unit = unit
        rebuildDisplay() // пересчёт из кэша, без запроса в сеть
    }

    func toggleFavorite() {
        guard let city = lastCity else { return }
        favorites.toggle(city)
        isFavorite = favorites.contains(city)
        onStateChange?(state)
    }

    func removeFavorite(at index: Int) {
        favorites.remove(at: index)
        if let city = lastCity {
            isFavorite = favorites.contains(city)
            onStateChange?(state)
        }
    }

    // MARK: - Универсальная загрузка

    private func load(_ operation: @escaping () async throws -> City) {
        lastOperation = operation
        loadTask?.cancel() // новый запрос отменяет предыдущий
        state = .loading

        loadTask = Task { [weak self] in
            guard let self = self else { return }
            do {
                let city = try await operation()
                try Task.checkCancellation()
                let forecast = try await self.service.fetchForecast(for: city)
                try Task.checkCancellation()
                self.lastCity = city
                self.lastResponse = forecast
                self.rebuildDisplay()
                self.state = .loaded
            } catch is CancellationError {
                // отменено новым запросом — состояние не трогаем
            } catch {
                if Task.isCancelled { return }
                self.state = .error(error.localizedDescription)
            }
        }
    }

    // MARK: - Преобразование ответа в строки для UI

    private func rebuildDisplay() {
        guard let response = lastResponse, let city = lastCity else { return }
        let c = response.current
        isFavorite = favorites.contains(city)

        current = CurrentWeatherDisplay(
            cityName: city.displayName,
            temperature: formatTemp(c.temperature2m),
            description: WeatherCode.description(for: c.weatherCode),
            iconName: WeatherCode.iconName(for: c.weatherCode, isDay: c.isDay == 1),
            feelsLike: formatTemp(c.apparentTemperature),
            humidity: "\(c.relativeHumidity2m)%",
            wind: formatWind(c.windSpeed10m),
            isDay: c.isDay == 1
        )

        hourly = response.hourly.time.indices.map { i in
            HourlyItem(
                time: i == 0 ? "Сейчас" : String(response.hourly.time[i].suffix(5)),
                iconName: WeatherCode.iconName(for: response.hourly.weatherCode[i]),
                temperature: formatTemp(response.hourly.temperature2m[i])
            )
        }

        daily = response.daily.time.indices.map { i in
            let date = dayParser.date(from: response.daily.time[i])
            let weekday = i == 0
                ? "Сегодня"
                : (date.map { weekdayFormatter.string(from: $0).capitalized } ?? "—")
            return DailyForecastItem(
                weekday: weekday,
                iconName: WeatherCode.iconName(for: response.daily.weatherCode[i]),
                minTemp: formatTemp(response.daily.temperature2mMin[i]),
                maxTemp: formatTemp(response.daily.temperature2mMax[i])
            )
        }
    }

    private func formatTemp(_ celsius: Double) -> String {
        let value = unit == .celsius ? celsius : celsius * 9 / 5 + 32
        return "\(Int(value.rounded()))°"
    }

    private func formatWind(_ kmh: Double) -> String {
        if unit == .celsius { return "\(Int(kmh.rounded())) км/ч" }
        return "\(Int((kmh * 0.621371).rounded())) миль/ч"
    }
}
