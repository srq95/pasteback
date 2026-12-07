import Darwin
import Foundation
import OSLog

/// Hands memory the app has freed back to macOS. Called when PasteBack goes
/// idle and when Settings closes. Recent macOS versions mostly do this on
/// their own (it often returns nothing); it's cheap, so it stays as a
/// safety net for older ones.
enum MemoryRelief {
    static func returnUnusedMemory() {
        let returned = malloc_zone_pressure_relief(nil, 0)
        logger.info("Returned \(returned / 1024) KB of unused memory")
    }

    private static let logger = Logger(subsystem: "io.github.srq95.pasteback", category: "memory")
}
