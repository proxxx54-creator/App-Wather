import Foundation

final class FavoritesStore {
    private let defaults: UserDefaults
    private let key = "favoriteCities"
    private(set) var cities: [City] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode([City].self, from: data) {
            cities = saved
        }
    }

    func contains(_ city: City) -> Bool {
        cities.contains { $0.identifier == city.identifier }
    }

    func toggle(_ city: City) {
        if let index = cities.firstIndex(where: { $0.identifier == city.identifier }) {
            cities.remove(at: index)
        } else {
            cities.append(city)
        }
        save()
    }

    func remove(at index: Int) {
        guard cities.indices.contains(index) else { return }
        cities.remove(at: index)
        save()
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(cities), forKey: key)
    }
}
