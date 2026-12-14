//
//  WeatherAppTests.swift
//  WeatherAppTests
//
//  Created by Artem  on 14.12.2026.
//

import XCTest
@testable import My_Wather_APP

// MARK: - Моки

final class MockWeatherService: WeatherServiceProtocol {
    var cityResult: Result<City, Error> = .failure(NetworkError.cityNotFound)
    var forecastResult: Result<ForecastResponse, Error> = .failure(NetworkError.noConnection)
    private(set) var fetchCount = 0

    func searchCity(_ query: String) async throws -> City { try cityResult.get() }

    func fetchForecast(for city: City) async throws -> ForecastResponse {
        fetchCount += 1
        return try forecastResult.get()
    }
}

final class MockLocationService: LocationServiceProtocol {
    var result: Result<City, Error> = .failure(LocationError.unavailable)
    func requestCity() async throws -> City { try result.get() }
}

// MARK: - Тестовые данные

enum TestData {
    static let city = City(id: 1, name: "Москва", latitude: 55.75, longitude: 37.62, country: "Россия", admin1: nil)

    static let forecast = ForecastResponse(
        current: CurrentWeather(
            temperature2m: 20, relativeHumidity2m: 60, apparentTemperature: 18,
            isDay: 1, weatherCode: 0, windSpeed10m: 10
        ),
        hourly: HourlyWeather(time: ["2026-12-14T12:00"], temperature2m: [20], weatherCode: [0]),
        daily: DailyWeather(time: ["2026-12-14"], weatherCode: [0], temperature2mMax: [22], temperature2mMin: [15])
    )
}

// MARK: - Тесты ViewModel

final class WeatherViewModelTests: XCTestCase {

    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "tests-\(UUID().uuidString)" // изолированное хранилище на каждый тест
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    @MainActor
    private func makeViewModel(service: MockWeatherService = MockWeatherService(),
                               location: MockLocationService = MockLocationService()) -> WeatherViewModel {
        WeatherViewModel(service: service, location: location,
                         favorites: FavoritesStore(defaults: defaults),
                         settings: SettingsStore(defaults: defaults))
    }

    @MainActor
    private func expectLoaded(_ vm: WeatherViewModel, action: () -> Void) async {
        let exp = expectation(description: "loaded")
        vm.onStateChange = { state in
            if case .loaded = state { exp.fulfill() }
        }
        action()
        await fulfillment(of: [exp], timeout: 2)
    }

    @MainActor
    func testSearchSuccess() async {
        let service = MockWeatherService()
        service.cityResult = .success(TestData.city)
        service.forecastResult = .success(TestData.forecast)
        let vm = makeViewModel(service: service)

        await expectLoaded(vm) { vm.search(query: "Москва") }

        XCTAssertEqual(vm.current?.cityName, "Москва, Россия")
        XCTAssertEqual(vm.current?.temperature, "20°")
        XCTAssertEqual(vm.daily.count, 1)
        XCTAssertEqual(vm.hourly.first?.time, "Сейчас")
    }

    @MainActor
    func testCityNotFoundShowsError() async {
        let vm = makeViewModel() // мок по умолчанию возвращает cityNotFound
        let exp = expectation(description: "error")
        vm.onStateChange = { state in
            if case .error = state { exp.fulfill() }
        }

        vm.search(query: "Абырвалг")
        await fulfillment(of: [exp], timeout: 2)

        XCTAssertNil(vm.current)
        if case .error(let message) = vm.state {
            XCTAssertEqual(message, NetworkError.cityNotFound.localizedDescription)
        } else {
            XCTFail("Ожидалось состояние error")
        }
    }

    @MainActor
    func testToggleUnitsConvertsFromCacheWithoutRefetch() async {
        let service = MockWeatherService()
        service.cityResult = .success(TestData.city)
        service.forecastResult = .success(TestData.forecast)
        let vm = makeViewModel(service: service)
        await expectLoaded(vm) { vm.search(query: "Москва") }

        vm.toggleUnits()

        XCTAssertEqual(vm.unit, .fahrenheit)
        XCTAssertEqual(vm.current?.temperature, "68°") // 20°C = 68°F
        XCTAssertEqual(service.fetchCount, 1) // повторного запроса не было
    }

    @MainActor
    func testFavoriteToggleAndPersistence() async {
        let service = MockWeatherService()
        service.cityResult = .success(TestData.city)
        service.forecastResult = .success(TestData.forecast)
        let vm = makeViewModel(service: service)
        await expectLoaded(vm) { vm.search(query: "Москва") }

        XCTAssertFalse(vm.isFavorite)
        vm.toggleFavorite()
        XCTAssertTrue(vm.isFavorite)

        let restored = FavoritesStore(defaults: defaults) // «перезапуск приложения»
        XCTAssertTrue(restored.contains(TestData.city))

        vm.toggleFavorite()
        XCTAssertFalse(vm.isFavorite)
    }

    @MainActor
    func testLocationDeniedShowsError() async {
        let location = MockLocationService()
        location.result = .failure(LocationError.denied)
        let vm = makeViewModel(location: location)
        let exp = expectation(description: "error")
        vm.onStateChange = { state in
            if case .error = state { exp.fulfill() }
        }

        vm.loadCurrentLocation()
        await fulfillment(of: [exp], timeout: 2)

        if case .error(let message) = vm.state {
            XCTAssertEqual(message, LocationError.denied.localizedDescription)
        } else {
            XCTFail("Ожидалось состояние error")
        }
    }
}
