import Foundation

enum BootMode: String, CaseIterable, Identifiable {
    case stock = "iOS 16.7.16 (Stock VM)"
    case jailbroken = "iOS 16.7.16 (Jailbroken)"
    case rootTerminal = "XNU Root Terminal"
    
    var id: String { rawValue }
    
    var subtitle: String {
        switch self {
        case .stock:
            return "Build 20H392 • Clean Patched XNU"
        case .jailbroken:
            return "unc0ver Console • ElleKit + Sileo Ready"
        case .rootTerminal:
            return "Single-User ARM64 Darwin Shell (root#)"
        }
    }
    
    var bootArgs: String {
        let base = "debug=0x14e serial=3 rd=disk0"
        switch self {
        case .stock:
            return base
        case .jailbroken:
            return "\(base) amfi=0 cs_enforcement_disable=1 -v"
        case .rootTerminal:
            return "\(base) amfi=0 cs_enforcement_disable=1 -s -v"
        }
    }
}
