import Foundation


import Foundation

enum NetworkError: LocalizedError {
    case invalidURL
    case cityNotFound
    case server(Int)
    case decoding
    case noConnection

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Не удалось собрать запрос."
        case .cityNotFound: return "Город не найден. Проверьте название."
        case .server(let code): return "Сервер вернул ошибку (\(code)). Попробуйте позже."
        case .decoding: return "Не удалось разобрать ответ сервера."
        case .noConnection: return "Нет соединения с интернетом."
        }
    }
}

// Протокол позволит потом подменить сервис моком в unit-тестах — плюс к оценке
protocol WeatherServiceProtocol {
    func searchCity(_ query: String) async throws -> City
    func fetchForecast(for city: City) async throws -> ForecastResponse
}

final class WeatherService: WeatherServiceProtocol {
    private let session: URLSession
    private let decoder: JSONDecoder

    init(session: URLSession = .shared) {
        self.session = session
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        self.decoder = decoder
    }

    func searchCity(_ query: String) async throws -> City {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: query),
            URLQueryItem(name: "count", value: "1"),
            URLQueryItem(name: "language", value: "ru"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components.url else { throw NetworkError.invalidURL }
        let response: GeocodingResponse = try await request(url)
        guard let city = response.results?.first else { throw NetworkError.cityNotFound }
        return city
    }

    func fetchForecast(for city: City) async throws -> ForecastResponse {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(city.latitude)),
            URLQueryItem(name: "longitude", value: String(city.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m"),
            URLQueryItem(name: "hourly", value: "temperature_2m,weather_code"),
            URLQueryItem(name: "forecast_hours", value: "24"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "forecast_days", value: "7"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        guard let url = components.url else { throw NetworkError.invalidURL }
        return try await request(url)
    }

    // Один универсальный метод запроса для всех endpoint'ов
    private func request<T: Decodable>(_ url: URL) async throws -> T {
        do {
            let (data, response) = try await session.data(from: url)
            guard let http = response as? HTTPURLResponse else { throw NetworkError.noConnection }
            guard (200...299).contains(http.statusCode) else { throw NetworkError.server(http.statusCode) }
            do { return try decoder.decode(T.self, from: data) }
            catch { throw NetworkError.decoding }
        } catch let error as NetworkError {
            throw error
        } catch {
            throw NetworkError.noConnection
        }
    }
}

