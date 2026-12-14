import Foundation


// Поиск городов по названию

struct GeocodingResponse: Decodable  {
    let results: [City]?
}
struct City: Decodable {
    let id: Int
    let name: String
    let latitude: Double
    let longitude: Double
    let country: String?
    let admin1: String?
    
    var displeyName: String {
        if let country = country {return "\(name), \(country)"}
            return name
    }
}
