import SwiftUI

enum PackageManagerChoice: String, CaseIterable, Identifiable {
    case sileo = "Sileo"
    case cydia = "Cydia"
    case both = "Sileo + Cydia"

    var id: String { rawValue }

    var bootstrapCommand: String {
        switch self {
        case .sileo:
            return "sileodebootstrap"
        case .cydia:
            return "cydia-bootstrap"
        case .both:
            return "sileo-cydia-bootstrap"
        }
    }
}
