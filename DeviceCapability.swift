import Foundation
import Darwin

@_silgen_name("csops")
func csops(_ pid: pid_t, _ ops: UInt32, _ useraddr: UnsafeMutableRawPointer?, _ usersize: Int) -> Int32

struct DeviceCapability {
    static var totalRAMMB: Int {
        Int(ProcessInfo.processInfo.physicalMemory / (1024 * 1024))
    }
    
    static var safeGuestRAMMB: Int {
        if totalRAMMB >= 7500 {
            return 3584
        } else if totalRAMMB >= 5500 {
            return 2560
        } else {
            return 1792
        }
    }
    
    static var isLowRAMDevice: Bool {
        totalRAMMB < 5500
    }
    
    static var isJITEnabled: Bool {
        var flags: UInt32 = 0
        let CS_OPS_STATUS: UInt32 = 0
        let CS_DEBUGGED: UInt32 = 0x10000000
        let result = csops(getpid(), CS_OPS_STATUS, &flags, MemoryLayout<UInt32>.size)
        return result == 0 && (flags & CS_DEBUGGED) != 0
    }
}
