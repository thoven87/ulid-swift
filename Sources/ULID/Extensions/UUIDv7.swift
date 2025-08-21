//
//  UUIDv7.swift
//  ulid-swift
//
//  Created by Stevenson Michel on 11/19/24.
//

import Foundation

// MARK: - UUID Version 7 Support

extension UUID {
    /// Create a new UUID version 7 with current timestamp.
    ///
    /// Generates a UUID version 7 according to RFC 9562, using the current time
    /// as the timestamp component. UUID v7 provides lexicographic sorting
    /// capabilities similar to ULIDs while maintaining UUID compatibility.
    ///
    /// ## Format
    /// ```
    /// 0                   1                   2                   3
    /// 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1 2 3 4 5 6 7 8 9 0 1
    /// +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    /// |                           unix_ts_ms                          |
    /// +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    /// |          unix_ts_ms           |  ver  |       rand_a          |
    /// +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    /// |var|                        rand_b                             |
    /// +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    /// |                            rand_b                             |
    /// +-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+
    /// ```
    ///
    /// ## Example
    /// ```swift
    /// let uuid7 = UUID(version7: ())
    /// print(uuid7.uuidString) // "017F22E2-79B0-7CC3-98C4-DC0C0C07398F"
    /// print(uuid7.isVersion7) // true
    /// ```
    public init(version7: ()) {
        let timestampMs = UInt64(Date().timeIntervalSince1970 * 1000)
        self.init(version7Timestamp: timestampMs)
    }

    /// Create a new UUID version 7 with specific timestamp.
    ///
    /// Generates a UUID version 7 with a custom timestamp value. The timestamp
    /// is automatically clamped to 48 bits (maximum ~8,925 years from Unix epoch).
    ///
    /// - Parameter timestampMs: Milliseconds since Unix epoch (January 1, 1970, 00:00:00 UTC)
    ///
    /// ## Example
    /// ```swift
    /// let timestamp: UInt64 = 1645557742000 // February 22, 2022
    /// let uuid7 = UUID(version7Timestamp: timestamp)
    /// assert(uuid7.version7Timestamp == timestamp)
    /// ```
    ///
    /// ## Use Cases
    /// - Creating deterministic UUIDs for testing
    /// - Backdating UUIDs for historical data
    /// - Batch processing with consistent timestamps
    public init(version7Timestamp timestampMs: UInt64) {
        let clampedTimestamp = min(timestampMs, 0xFFFF_FFFF_FFFF)  // 48-bit max

        // Generate random data
        var generator = SystemRandomNumberGenerator()
        let randomData = (0..<10).map { _ in UInt8.random(in: 0...255, using: &generator) }

        // Build UUID v7 bytes
        var bytes: [UInt8] = []
        bytes.reserveCapacity(16)

        // First 48 bits: timestamp in milliseconds (big-endian)
        bytes.append(UInt8((clampedTimestamp >> 40) & 0xFF))
        bytes.append(UInt8((clampedTimestamp >> 32) & 0xFF))
        bytes.append(UInt8((clampedTimestamp >> 24) & 0xFF))
        bytes.append(UInt8((clampedTimestamp >> 16) & 0xFF))
        bytes.append(UInt8((clampedTimestamp >> 8) & 0xFF))
        bytes.append(UInt8(clampedTimestamp & 0xFF))

        // Next 16 bits: 4-bit version (7) + 12-bit random
        let versionAndRandom =
            (UInt16(7) << 12) | (UInt16(randomData[0]) << 4) | (UInt16(randomData[1]) >> 4)
        bytes.append(UInt8((versionAndRandom >> 8) & 0xFF))
        bytes.append(UInt8(versionAndRandom & 0xFF))

        // Next 16 bits: 2-bit variant (10) + 14-bit random
        let variantAndRandom =
            (UInt16(0b10) << 14) | ((UInt16(randomData[1]) & 0x0F) << 10)
            | (UInt16(randomData[2]) << 2) | (UInt16(randomData[3]) >> 6)
        bytes.append(UInt8((variantAndRandom >> 8) & 0xFF))
        bytes.append(UInt8(variantAndRandom & 0xFF))

        // Remaining 48 bits: random data
        bytes.append((randomData[3] & 0x3F) << 2 | (randomData[4] >> 6))
        bytes.append((randomData[4] & 0x3F) << 2 | (randomData[5] >> 6))
        bytes.append((randomData[5] & 0x3F) << 2 | (randomData[6] >> 6))
        bytes.append((randomData[6] & 0x3F) << 2 | (randomData[7] >> 6))
        bytes.append((randomData[7] & 0x3F) << 2 | (randomData[8] >> 6))
        bytes.append((randomData[8] & 0x3F) << 2 | (randomData[9] >> 6))

        self.init(
            uuid: (
                bytes[0], bytes[1], bytes[2], bytes[3],
                bytes[4], bytes[5], bytes[6], bytes[7],
                bytes[8], bytes[9], bytes[10], bytes[11],
                bytes[12], bytes[13], bytes[14], bytes[15]
            )
        )
    }

    /// Check if this UUID is version 7.
    ///
    /// Returns `true` if this UUID was created as version 7, which means it contains
    /// a valid timestamp and follows the RFC 9562 specification.
    ///
    /// ## Example
    /// ```swift
    /// let uuid7 = UUID(version7: ())
    /// let uuid4 = UUID()
    ///
    /// print(uuid7.isVersion7) // true
    /// print(uuid4.isVersion7) // false
    /// ```
    public var isVersion7: Bool {
        let bytes = withUnsafeBytes(of: uuid) { Array($0) }
        return (bytes[6] >> 4) == 7
    }

    /// Extract timestamp from UUID v7 (returns nil if not version 7).
    ///
    /// Returns the 48-bit timestamp component as milliseconds since Unix epoch.
    /// Only works for UUID version 7; returns `nil` for other UUID versions.
    ///
    /// ## Example
    /// ```swift
    /// let uuid7 = UUID(version7Timestamp: 1645557742000)
    /// if let timestamp = uuid7.version7Timestamp {
    ///     print("Created at: \(timestamp)ms since epoch")
    /// }
    ///
    /// let uuid4 = UUID()
    /// print(uuid4.version7Timestamp) // nil
    /// ```
    ///
    /// ## Return Value
    /// - For UUID v7: Milliseconds since Unix epoch (0 to 2^48-1)
    /// - For other versions: `nil`
    public var version7Timestamp: UInt64? {
        guard isVersion7 else { return nil }

        let bytes = withUnsafeBytes(of: uuid) { Array($0) }

        var timestamp: UInt64 = 0
        for i in 0..<6 {
            timestamp = (timestamp << 8) | UInt64(bytes[i])
        }
        return timestamp
    }

    /// Extract timestamp as Date from UUID v7 (returns nil if not version 7).
    ///
    /// Converts the timestamp component to a Foundation `Date` object.
    /// This is a convenience property that combines timestamp extraction and conversion.
    ///
    /// ## Example
    /// ```swift
    /// let uuid7 = UUID(version7: ())
    /// if let date = uuid7.version7Date {
    ///     print("UUID created at: \(date)")
    /// }
    /// ```
    ///
    /// ## Return Value
    /// - For UUID v7: `Date` representing the creation time
    /// - For other versions: `nil`
    public var version7Date: Date? {
        guard let timestamp = version7Timestamp else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000.0)
    }
}

// MARK: - ULID to UUID v7 Conversion

extension ULID {
    /// Convert ULID to UUID v7 format (preserves timestamp and randomness).
    ///
    /// Creates a new UUID version 7 using the same timestamp as the ULID.
    /// The randomness component is regenerated since UUID v7 has a different
    /// bit layout than ULID.
    ///
    /// This conversion maintains temporal ordering between the original ULID
    /// and the resulting UUID v7.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// let uuid7 = ulid.uuidv7
    ///
    /// // Timestamps should be very close (within the same millisecond)
    /// assert(abs(ulid.timestampMs - uuid7.version7Timestamp!) < 2)
    /// ```
    ///
    /// ## Note
    /// While timestamps are preserved, the specific randomness values differ
    /// due to different bit layouts between ULID and UUID v7 formats.
    public var uuidv7: UUID {
        UUID(version7Timestamp: timestampMs)
    }

    /// Initialize ULID from UUID v7 (returns nil if not version 7).
    ///
    /// Converts a UUID version 7 to a ULID by extracting the timestamp and
    /// reconstructing randomness data. The conversion preserves the timestamp
    /// but generates new randomness due to different bit layouts.
    ///
    /// - Parameter uuidv7: A UUID version 7 to convert
    /// - Returns: A new ULID with the same timestamp, or `nil` if the UUID is not version 7
    ///
    /// ## Example
    /// ```swift
    /// let uuid7 = UUID(version7: ())
    /// if let ulid = ULID(uuidv7: uuid7) {
    ///     assert(ulid.timestampMs == uuid7.version7Timestamp)
    ///     print("Converted UUID v7 to ULID: \(ulid)")
    /// }
    ///
    /// let uuid4 = UUID()
    /// let invalidUlid = ULID(uuidv7: uuid4) // nil
    /// ```
    ///
    /// ## Use Cases
    /// - Converting existing UUID v7 data to ULID format
    /// - Interfacing between systems using different identifier formats
    /// - Migrating from UUID v7 to ULID while preserving chronological data
    public init?(uuidv7: UUID) {
        guard let timestamp = uuidv7.version7Timestamp else { return nil }

        // Extract randomness from UUID v7
        let bytes = withUnsafeBytes(of: uuidv7.uuid) { Array($0) }

        // Build randomness data from UUID v7 random bits
        var randomness = Data()
        randomness.reserveCapacity(10)

        // Extract 12-bit random from version field
        let versionRandom = ((UInt16(bytes[6]) & 0x0F) << 8) | UInt16(bytes[7])
        randomness.append(UInt8((versionRandom >> 4) & 0xFF))
        randomness.append(UInt8((versionRandom << 4) & 0xF0))

        // Extract 14-bit random from variant field
        let variantRandom = ((UInt16(bytes[8]) & 0x3F) << 8) | UInt16(bytes[9])
        randomness[1] |= UInt8((variantRandom >> 10) & 0x0F)
        randomness.append(UInt8((variantRandom >> 2) & 0xFF))
        randomness.append(UInt8((variantRandom << 6) & 0xC0))

        // Extract remaining 48 bits of randomness
        for i in 10..<16 {
            randomness[randomness.count - 1] |= (bytes[i] >> 2)
            if i < 15 {
                randomness.append((bytes[i] << 6) | (bytes[i + 1] >> 2))
            }
        }

        // Pad randomness to 10 bytes if needed
        while randomness.count < 10 {
            randomness.append(0)
        }

        do {
            self = try ULID(timestamp: timestamp, randomness: randomness)
        } catch {
            return nil
        }
    }
}
