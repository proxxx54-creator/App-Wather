import Foundation


struct GeocodingResponse: Decodable {
    let results: [City]?
}

struct City: Decodable {
    let id: Int
    let name: String
    let latitude: Double
    let longitude: Double
    let country: String?
    let admin1: String?
    
    var displayName: String {
        if let country = country { return "\(name), \(country)" }
        return name
    }
}
struct ForecastResponse: Decodable {
    let current: CurrentWeather
    let hourly: HourlyWeather
    let daily: DailyWeather
}

struct CurrentWeather: Decodable {
    let temperature2m: Double
    let relativeHumidity2m: Int
    let apparentTemperature: Double
    let isDay: Int
    let weatherCode: Int
    let windSpeed10m: Double
}

struct HourlyWeather: Decodable {
    let time: [String]
    let temperature2m: [Double]
    let weatherCode: [Int]
}

struct DailyWeather: Decodable {
    let time: [String]
    let weatherCode: [Int]
    let temperature2mMax: [Double]
    let temperature2mMin: [Double]
}

enum WeatherCode {
    static func description(for code: Int) -> String {
        switch code {
        case 0: return "Ясно"
        case 1: return "Малооблачно"
        case 2: return "Переменная облачность"
        case 3: return "Пасмурно"
        case 45, 48: return "Туман"
        case 51, 53, 55: return "Морось"
        case 56, 57: return "Ледяная морось"
        case 61: return "Небольшой дождь"
        case 63: return "Дождь"
        case 65: return "Сильный дождь"
        case 66, 67: return "Ледяной дождь"
        case 71: return "Небольшой снег"
        case 73: return "Снег"
        case 75: return "Сильный снег"
        case 77: return "Снежная крупа"
        case 80, 81, 82: return "Ливень"
        case 85, 86: return "Снегопад"
        case 95: return "Гроза"
        case 96, 99: return "Гроза с градом"
        default: return "Неизвестно"
        }
    }

    static func iconName(for code: Int, isDay: Bool = true) -> String {
        switch code {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55: return "cloud.drizzle.fill"
        case 56, 57, 66, 67: return "cloud.sleet.fill"
        case 61, 63, 65: return "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 80, 81, 82: return "cloud.heavyrain.fill"
        case 95: return "cloud.bolt.rain.fill"
        case 96, 99: return "cloud.bolt.hail.fill"
        default: return "questionmark.circle.fill"
        }
    }
}
