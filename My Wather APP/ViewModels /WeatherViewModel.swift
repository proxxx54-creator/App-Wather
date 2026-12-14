import Foundation

// Готовые для отображения строки — ViewController не форматирует ничего сам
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

    // MARK: - Внутреннее
    private let service: WeatherServiceProtocol
    private var loadTask: Task<Void, Never>?
    private var lastQuery: String?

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

    init(service: WeatherServiceProtocol) {
        self.service = service
    }

    // MARK: - Действия
    func search(query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        lastQuery = trimmed
        loadTask?.cancel()          // новый поиск отменяет предыдущий запрос
        state = .loading

        loadTask = Task { [weak self] in
            guard let self = self else { return }
            do {
                let city = try await self.service.searchCity(trimmed)
                try Task.checkCancellation()
                let forecast = try await self.service.fetchForecast(for: city)
                try Task.checkCancellation()
                self.buildDisplay(from: forecast, city: city)
                self.state = .loaded
            } catch is CancellationError {
                // запрос отменён новым поиском — состояние не трогаем
            } catch {
                if Task.isCancelled { return }
                self.state = .error(error.localizedDescription)
            }
        }
    }

    func retry() {
        if let query = lastQuery { search(query: query) }
    }

    // MARK: - Преобразование ответа в строки для UI
    private func buildDisplay(from response: ForecastResponse, city: City) {
        let c = response.current
        current = CurrentWeatherDisplay(
            cityName: city.displayName,
            temperature: Self.format(c.temperature2m),
            description: WeatherCode.description(for: c.weatherCode),
            iconName: WeatherCode.iconName(for: c.weatherCode, isDay: c.isDay == 1),
            feelsLike: Self.format(c.apparentTemperature),
            humidity: "\(c.relativeHumidity2m)%",
            wind: "\(Int(c.windSpeed10m.rounded())) км/ч",
            isDay: c.isDay == 1
        )

        hourly = response.hourly.time.indices.map { i in
            HourlyItem(
                time: i == 0 ? "Сейчас" : String(response.hourly.time[i].suffix(5)),
                iconName: WeatherCode.iconName(for: response.hourly.weatherCode[i]),
                temperature: Self.format(response.hourly.temperature2m[i])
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
                minTemp: Self.format(response.daily.temperature2mMin[i]),
                maxTemp: Self.format(response.daily.temperature2mMax[i])
            )
        }
    }

    private static func format(_ value: Double) -> String {
        "\(Int(value.rounded()))°"
    }
}
