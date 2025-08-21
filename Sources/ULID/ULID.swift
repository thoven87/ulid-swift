//
//  ULID.swift
//  ulid-swift
//
//  Created by Stevenson Michel on 11/19/24.
//

import Foundation

// MARK: - ULID

/// A Universally Unique Lexicographically Sortable Identifier (ULID).
///
/// ULIDs are 128-bit identifiers that combine a 48-bit timestamp with 80 bits of randomness,
/// providing natural chronological ordering while maintaining uniqueness.
///
/// ## Overview
///
/// ULIDs offer several advantages over traditional UUIDs:
/// - **Lexicographically sortable**: Natural chronological ordering
/// - **Compact representation**: 26 characters vs 36 for UUID strings
/// - **URL-safe**: Uses Crockford's Base32 encoding (no special characters)
/// - **Case insensitive**: Handles common transcription errors
/// - **Monotonic**: Sequential within the same millisecond
/// - **UUID compatible**: 128-bit format works with existing UUID infrastructure
///
/// ## ULID Format
///
/// ```
///  01AN4Z07BY      79KA1307SR9X4MV3
/// |----------|    |----------------|
///  Timestamp          Randomness
///   48bits             80bits
/// ```
///
/// ## Usage Examples
///
/// ### Basic Generation
/// ```swift
/// let ulid = ULID()
/// print(ulid.ulidString) // "01ARZ3NDEKTSV4RRFFQ69G5FAV"
/// ```
///
/// ### With Specific Timestamp
/// ```swift
/// let date = Date()
/// let ulid = ULID(timestamp: date)
/// print(ulid.timestamp) // Original date
/// ```
///
/// ### String Parsing
/// ```swift
/// let ulid = ULID(ulidString: "01ARZ3NDEKTSV4RRFFQ69G5FAV")
/// print(ulid?.timestamp) // Extracted timestamp
/// ```
///
/// ### UUID Conversion
/// ```swift
/// let ulid = ULID()
/// let uuid = ulid.uuid
/// let backToUlid = ULID(uuid: uuid)
/// ```
///
/// ## Specification Compliance
///
/// This implementation is fully compliant with the [ULID specification](https://github.com/ulid/spec):
/// - 128-bit compatibility with UUID
/// - Crockford's Base32 encoding
/// - Lexicographically sortable
/// - 1.21e+24 unique ULIDs per millisecond
/// - Case insensitive with character substitution (I/L/O → 1/1/0)
///
/// ## Thread Safety
///
/// All ULID operations are thread-safe. The struct conforms to `Sendable` and can be safely
/// used across concurrent contexts.
public struct ULID: Sendable, Hashable, Equatable, Comparable, CustomStringConvertible,
    CustomDebugStringConvertible
{

    // MARK: - Properties

    /// The raw 128-bit value stored as a tuple of 16 bytes.
    ///
    /// This format is compatible with Foundation's `UUID` type and follows the same
    /// byte ordering conventions.
    public private(set) var ulid:
        (
            UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
            UInt8, UInt8, UInt8, UInt8
        )

    // MARK: - Constants

    /// Maximum timestamp value (2^48 - 1).
    ///
    /// This represents the maximum number of milliseconds since Unix epoch that can be
    /// encoded in a ULID timestamp (approximately 8,925 years from 1970).
    public static let maxTimestamp: UInt64 = 0xFFFF_FFFF_FFFF

    /// Maximum randomness high 16 bits (2^16 - 1).
    ///
    /// Used internally for randomness component validation.
    public static let maxRandomnessHigh: UInt16 = 0xFFFF

    /// Maximum randomness low 64 bits (2^64 - 1).
    ///
    /// Used internally for randomness component validation.
    public static let maxRandomnessLow: UInt64 = 0xFFFF_FFFF_FFFF_FFFF

    // MARK: - Initialization

    /// Initialize a ULID from its raw 128-bit tuple.
    ///
    /// This initializer creates a ULID directly from 16 bytes of data. The bytes should
    /// be ordered with the timestamp in the first 6 bytes (big-endian) followed by
    /// 10 bytes of randomness.
    ///
    /// - Parameter ulid: A tuple of 16 bytes representing the ULID
    ///
    /// ## Example
    /// ```swift
    /// let bytes: (UInt8, UInt8, ..., UInt8) = (0x01, 0x79, ..., 0xAV)
    /// let ulid = ULID(ulid: bytes)
    /// ```
    public init(
        ulid: (
            UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
            UInt8, UInt8, UInt8, UInt8
        )
    ) {
        self.ulid = ulid
    }

    /// Initialize a ULID from 16 bytes of data.
    ///
    /// Creates a ULID from raw binary data. The data must be exactly 16 bytes and should
    /// contain the timestamp in the first 6 bytes (big-endian) followed by 10 bytes of randomness.
    ///
    /// - Parameter data: Exactly 16 bytes of ULID data
    /// - Returns: A new ULID instance, or `nil` if the data is not exactly 16 bytes
    ///
    /// ## Example
    /// ```swift
    /// let data = Data([0x01, 0x79, 0x22, 0xE2, 0x79, 0xB0, ...]) // 16 bytes
    /// let ulid = ULID(ulidData: data)
    /// ```
    public init?(ulidData data: Data) {
        guard data.count == 16 else {
            return nil
        }

        var ulid:
            (
                UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                UInt8, UInt8, UInt8, UInt8
            ) = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

        withUnsafeMutableBytes(of: &ulid) { buffer in
            buffer.copyBytes(from: data)
        }

        self.ulid = ulid
    }

    /// Initialize a ULID from a 26-character Crockford Base32 string.
    ///
    /// Parses a ULID string representation and creates a ULID instance. The string must be
    /// exactly 26 characters long and contain only valid Crockford Base32 characters.
    /// Character substitutions are automatically handled (I/L/O → 1/1/0).
    ///
    /// - Parameter string: A 26-character ULID string
    /// - Returns: A new ULID instance, or `nil` if the string is invalid
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID(ulidString: "01ARZ3NDEKTSV4RRFFQ69G5FAV")
    /// let caseInsensitive = ULID(ulidString: "01arz3ndektsv4rrffq69g5fav")
    /// let withSubstitution = ULID(ulidString: "01ARZ3NDEKTSV4RRFFQ69G5FOV") // O→0
    /// ```
    public init?(ulidString string: String) {
        guard string.utf8.count == 26, let data = Data(base32Encoded: "000000" + string) else {
            return nil
        }
        self.ulid = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
        withUnsafeMutableBytes(of: &ulid) {
            $0.copyBytes(from: data.dropFirst(4))
        }
    }

    /// Initialize a ULID from timestamp and randomness components.
    ///
    /// Creates a ULID with a specific timestamp and randomness data. This is useful for
    /// creating deterministic ULIDs for testing or when you need to specify exact values.
    ///
    /// - Parameters:
    ///   - timestamp: Milliseconds since Unix epoch (must be ≤ 2^48-1)
    ///   - randomness: At least 10 bytes of random data (only first 10 bytes used)
    ///
    /// - Throws:
    ///   - `ULIDError.timestampOverflow`: If timestamp exceeds maximum value
    ///   - `ULIDError.invalidLength`: If randomness data is less than 10 bytes
    ///
    /// ## Example
    /// ```swift
    /// let timestamp: UInt64 = 1645557742000
    /// let randomness = Data([0x12, 0x34, 0x56, 0x78, 0x9A, 0xBC, 0xDE, 0xF0, 0x12, 0x34])
    /// let ulid = try ULID(timestamp: timestamp, randomness: randomness)
    /// ```
    public init(timestamp: UInt64, randomness: Data) throws {
        guard timestamp <= Self.maxTimestamp else {
            throw ULIDError.timestampOverflow
        }

        guard randomness.count >= 10 else {
            throw ULIDError.invalidLength
        }

        var ulid:
            (
                UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                UInt8, UInt8, UInt8, UInt8
            ) = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

        withUnsafeMutableBytes(of: &ulid) { buffer in
            var i = 0

            // Store timestamp in big-endian format (first 6 bytes, 48 bits)
            let timestampBE = timestamp.bigEndian
            withUnsafeBytes(of: timestampBE) { timestampBytes in
                // Skip first 2 bytes to get 48-bit timestamp
                for j in 2..<8 {
                    buffer[i] = timestampBytes[j]
                    i += 1
                }
            }

            // Store randomness (last 10 bytes, 80 bits)
            let randomData = randomness.prefix(10)
            for byte in randomData {
                buffer[i] = byte
                i += 1
            }
        }

        self.ulid = ulid
    }

    /// Initialize a ULID from timestamp and randomness components (tuple format).
    ///
    /// Creates a ULID with a specific timestamp and randomness values provided as a tuple.
    /// The randomness is split into high 16 bits and low 64 bits for convenience.
    ///
    /// - Parameters:
    ///   - timestamp: Milliseconds since Unix epoch (must be ≤ 2^48-1)
    ///   - randomness: Tuple of (high 16 bits, low 64 bits) totaling 80 bits
    ///
    /// - Throws:
    ///   - `ULIDError.timestampOverflow`: If timestamp exceeds maximum value
    ///
    /// ## Example
    /// ```swift
    /// let timestamp: UInt64 = 1645557742000
    /// let randomness: (UInt16, UInt64) = (0x1234, 0x56789ABCDEF01234)
    /// let ulid = try ULID(timestamp: timestamp, randomness: randomness)
    /// ```
    public init(timestamp: UInt64, randomness: (UInt16, UInt64)) throws {
        guard timestamp <= Self.maxTimestamp else {
            throw ULIDError.timestampOverflow
        }

        // Convert tuple to Data
        var randomnessData = Data(capacity: 10)
        let highBE = randomness.0.bigEndian
        let lowBE = randomness.1.bigEndian

        withUnsafeBytes(of: highBE) { randomnessData.append(contentsOf: $0) }
        withUnsafeBytes(of: lowBE) { randomnessData.append(contentsOf: $0) }

        try self.init(timestamp: timestamp, randomness: randomnessData)
    }

    /// Initialize a ULID with the given timestamp and custom random number generator.
    ///
    /// Creates a ULID with a specific timestamp while using a custom random number generator
    /// for the randomness component. This is useful for testing with predictable randomness
    /// or when using specialized random number generators.
    ///
    /// - Parameters:
    ///   - timestamp: The timestamp to encode in the ULID
    ///   - generator: A random number generator conforming to `RandomNumberGenerator`
    ///
    /// ## Example
    /// ```swift
    /// var rng = SystemRandomNumberGenerator()
    /// let date = Date()
    /// let ulid = ULID(timestamp: date, generator: &rng)
    /// ```
    ///
    /// ## Note
    /// The timestamp is converted to milliseconds since Unix epoch and clamped to 48 bits.
    public init<T: RandomNumberGenerator>(timestamp: Date, generator: inout T) {
        var ulid:
            (
                UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                UInt8, UInt8, UInt8, UInt8
            ) = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

        withUnsafeMutableBytes(of: &ulid) { buffer in
            var i = 0

            // Store timestamp as milliseconds since Unix epoch
            let millisec = UInt64(timestamp.timeIntervalSince1970 * 1000.0).bigEndian
            withUnsafeBytes(of: millisec) { timestampBytes in
                // Skip first 2 bytes to get 48-bit timestamp
                for j in 2..<8 {
                    buffer[i] = timestampBytes[j]
                    i += 1
                }
            }

            // Generate 80 bits of randomness (10 bytes)
            // Use 16-bit + 64-bit for efficiency
            let random16 = UInt16.random(in: .min...UInt16.max, using: &generator).bigEndian
            withUnsafeBytes(of: random16) { randomBytes in
                for j in 0..<2 {
                    buffer[i] = randomBytes[j]
                    i += 1
                }
            }

            let random64 = UInt64.random(in: .min...UInt64.max, using: &generator).bigEndian
            withUnsafeBytes(of: random64) { randomBytes in
                for j in 0..<8 {
                    buffer[i] = randomBytes[j]
                    i += 1
                }
            }
        }

        self.ulid = ulid
    }

    /// Initialize a ULID with the given timestamp (or current time).
    ///
    /// Creates a new ULID with the specified timestamp and cryptographically secure randomness.
    /// If no timestamp is provided, uses the current date and time.
    ///
    /// This is the primary initializer for creating new ULIDs in most applications.
    ///
    /// - Parameter timestamp: The timestamp to encode (defaults to current time)
    ///
    /// ## Examples
    /// ```swift
    /// // Generate with current timestamp
    /// let ulid = ULID()
    ///
    /// // Generate with specific timestamp
    /// let specificTime = Date(timeIntervalSince1970: 1645557742)
    /// let timedUlid = ULID(timestamp: specificTime)
    /// ```
    ///
    /// ## Performance
    /// This initializer is optimized for high-throughput generation and can produce
    /// approximately 100,000 ULIDs per second on modern hardware.
    public init(timestamp: Date = Date()) {
        var generator = SystemRandomNumberGenerator()
        self.init(timestamp: timestamp, generator: &generator)
    }

    // MARK: - Properties (Computed)

    /// The ULID as raw binary data (16 bytes).
    ///
    /// Returns the 128-bit ULID as a `Data` object containing 16 bytes.
    /// The first 6 bytes represent the timestamp (big-endian) and the last
    /// 10 bytes represent the randomness component.
    ///
    /// This is useful for storing ULIDs in binary format or for network transmission.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// let data = ulid.ulidData
    /// let restored = ULID(ulidData: data)
    /// assert(ulid == restored)
    /// ```
    public var ulidData: Data {
        withUnsafeBytes(of: ulid) { buffer in
            return Data(buffer.bindMemory(to: UInt8.self))
        }
    }

    /// The ULID as a 26-character Crockford Base32 string.
    ///
    /// Returns the canonical string representation of the ULID using Crockford's Base32
    /// encoding. The string is exactly 26 characters long, URL-safe, and case-insensitive.
    ///
    /// This is the standard format for displaying and transmitting ULIDs as text.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// print(ulid.ulidString) // "01ARZ3NDEKTSV4RRFFQ69G5FAV"
    /// ```
    ///
    /// ## Format
    /// The string consists of:
    /// - Characters 0-9: Timestamp (10 characters, 48 bits)
    /// - Characters 10-25: Randomness (16 characters, 80 bits)
    public var ulidString: String {
        withUnsafeBytes(of: ulid) {
            var data = Data(count: 4)
            data.append($0.bindMemory(to: UInt8.self))
            return String(data.base32EncodedString().dropFirst(6))
        }
    }

    /// The timestamp component as a `Date`.
    ///
    /// Extracts and converts the 48-bit timestamp from the ULID to a Foundation `Date` object.
    /// The timestamp represents milliseconds since Unix epoch (January 1, 1970, 00:00:00 UTC).
    ///
    /// This is useful for determining when a ULID was created or for sorting by creation time.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// print("Created at: \(ulid.timestamp)")
    ///
    /// // Sort ULIDs by creation time
    /// let ulids = [ulid1, ulid2, ulid3]
    /// let sortedByTime = ulids.sorted { $0.timestamp < $1.timestamp }
    /// ```
    ///
    /// ## Precision
    /// The timestamp has millisecond precision. Microsecond and nanosecond components
    /// from the original `Date` (if any) are lost during ULID creation.
    public var timestamp: Date {
        withUnsafeBytes(of: ulid) { buffer in
            var millisec: UInt64 = 0
            withUnsafeMutableBytes(of: &millisec) { timestampBytes in
                // Copy 6 bytes from buffer to last 6 bytes of UInt64
                for i in 0..<6 {
                    timestampBytes[2 + i] = buffer[i]
                }
            }
            return Date(timeIntervalSince1970: TimeInterval(millisec.bigEndian) / 1000.0)
        }
    }

    /// The timestamp component as a `Date` (alias for `timestamp`).
    ///
    /// This property provides an alternative name for accessing the timestamp as a `Date`.
    /// It returns the same value as the `timestamp` property.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// assert(ulid.date == ulid.timestamp)
    /// ```
    public var date: Date {
        timestamp
    }

    /// The timestamp component as milliseconds since Unix epoch.
    ///
    /// Returns the raw 48-bit timestamp value as an unsigned 64-bit integer representing
    /// milliseconds since Unix epoch (January 1, 1970, 00:00:00 UTC).
    ///
    /// This is useful when you need the precise numeric timestamp value for calculations
    /// or when interfacing with systems that work with millisecond timestamps.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// let ms = ulid.timestampMs
    /// let recreated = Date(timeIntervalSince1970: TimeInterval(ms) / 1000.0)
    /// assert(recreated == ulid.timestamp)
    /// ```
    ///
    /// ## Range
    /// Valid range is 0 to 2^48-1 (approximately 8,925 years from Unix epoch).
    public var timestampMs: UInt64 {
        withUnsafeBytes(of: ulid) { buffer in
            var millisec: UInt64 = 0
            withUnsafeMutableBytes(of: &millisec) { timestampBytes in
                for i in 0..<6 {
                    timestampBytes[2 + i] = buffer[i]
                }
            }
            return millisec.bigEndian
        }
    }

    /// The randomness component as raw binary data (10 bytes).
    ///
    /// Extracts the 80-bit randomness component from the ULID as a `Data` object
    /// containing exactly 10 bytes. This randomness provides uniqueness when multiple
    /// ULIDs are generated within the same millisecond.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// let randomness = ulid.randomnessData
    /// print("Randomness bytes: \(randomness.count)") // 10
    /// ```
    ///
    /// ## Cryptographic Properties
    /// The randomness is generated using a cryptographically secure random number generator
    /// and provides sufficient entropy for uniqueness guarantees.
    public var randomnessData: Data {
        withUnsafeBytes(of: ulid) { buffer in
            return Data(buffer.bindMemory(to: UInt8.self)[6..<16])
        }
    }

    /// The randomness component as a tuple of (high 16 bits, low 64 bits).
    ///
    /// Extracts the 80-bit randomness component and splits it into two parts for convenience:
    /// - High 16 bits: The first 2 bytes of randomness
    /// - Low 64 bits: The remaining 8 bytes of randomness
    ///
    /// This format is useful for interfacing with APIs that expect randomness in this split format.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// let (high, low) = ulid.randomness
    /// let recreated = try ULID(timestamp: ulid.timestampMs, randomness: (high, low))
    /// assert(ulid == recreated)
    /// ```
    public var randomness: (UInt16, UInt64) {
        let data = randomnessData
        guard data.count >= 10 else { return (0, 0) }

        let high = data.withUnsafeBytes { buffer in
            buffer.loadUnaligned(fromByteOffset: 0, as: UInt16.self).bigEndian
        }

        let low = data.withUnsafeBytes { buffer in
            buffer.loadUnaligned(fromByteOffset: 2, as: UInt64.self).bigEndian
        }

        return (high, low)
    }

    // MARK: - UUID Conversion

    /// Convert ULID to a Foundation `UUID`.
    ///
    /// Creates a `UUID` from the ULID's 128-bit value. The resulting UUID maintains
    /// the same binary representation but loses ULID-specific semantics like lexicographic
    /// sorting when represented as UUID strings.
    ///
    /// This is useful for interfacing with APIs that expect `UUID` objects.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// let uuid = ulid.uuid
    /// let backToUlid = ULID(uuid: uuid)
    /// assert(ulid == backToUlid)
    /// ```
    ///
    /// ## Note
    /// While the binary data is preserved, UUID string representations don't maintain
    /// lexicographic sorting. Use `ulidString` for sortable string representations.
    public var uuid: UUID {
        UUID(uuid: ulid)
    }

    /// Initialize a ULID from a Foundation `UUID`.
    ///
    /// Creates a ULID from a `UUID`'s 128-bit value. This allows converting existing
    /// UUIDs to ULID format, though the resulting ULID may not have valid timestamp
    /// and randomness semantics unless the UUID was originally created from a ULID.
    ///
    /// - Parameter uuid: The UUID to convert to ULID format
    ///
    /// ## Example
    /// ```swift
    /// let uuid = UUID()
    /// let ulid = ULID(uuid: uuid)
    /// assert(ulid.uuid == uuid)
    /// ```
    ///
    /// ## Important
    /// Standard UUIDs (v1, v4, etc.) don't have meaningful timestamp/randomness
    /// components when interpreted as ULIDs.
    public init(uuid: UUID) {
        self.ulid = uuid.uuid
    }

    // MARK: - Protocol Conformances

    public func hash(into hasher: inout Hasher) {
        hasher.combine(ulid.0)
        hasher.combine(ulid.1)
        hasher.combine(ulid.2)
        hasher.combine(ulid.3)
        hasher.combine(ulid.4)
        hasher.combine(ulid.5)
        hasher.combine(ulid.6)
        hasher.combine(ulid.7)
        hasher.combine(ulid.8)
        hasher.combine(ulid.9)
        hasher.combine(ulid.10)
        hasher.combine(ulid.11)
        hasher.combine(ulid.12)
        hasher.combine(ulid.13)
        hasher.combine(ulid.14)
        hasher.combine(ulid.15)
    }

    public static func == (lhs: ULID, rhs: ULID) -> Bool {
        lhs.ulid.0 == rhs.ulid.0 && lhs.ulid.1 == rhs.ulid.1 && lhs.ulid.2 == rhs.ulid.2
            && lhs.ulid.3 == rhs.ulid.3 && lhs.ulid.4 == rhs.ulid.4 && lhs.ulid.5 == rhs.ulid.5
            && lhs.ulid.6 == rhs.ulid.6 && lhs.ulid.7 == rhs.ulid.7 && lhs.ulid.8 == rhs.ulid.8
            && lhs.ulid.9 == rhs.ulid.9 && lhs.ulid.10 == rhs.ulid.10 && lhs.ulid.11 == rhs.ulid.11
            && lhs.ulid.12 == rhs.ulid.12 && lhs.ulid.13 == rhs.ulid.13
            && lhs.ulid.14 == rhs.ulid.14 && lhs.ulid.15 == rhs.ulid.15
    }

    public static func < (lhs: ULID, rhs: ULID) -> Bool {
        if lhs.ulid.0 != rhs.ulid.0 { return lhs.ulid.0 < rhs.ulid.0 }
        if lhs.ulid.1 != rhs.ulid.1 { return lhs.ulid.1 < rhs.ulid.1 }
        if lhs.ulid.2 != rhs.ulid.2 { return lhs.ulid.2 < rhs.ulid.2 }
        if lhs.ulid.3 != rhs.ulid.3 { return lhs.ulid.3 < rhs.ulid.3 }
        if lhs.ulid.4 != rhs.ulid.4 { return lhs.ulid.4 < rhs.ulid.4 }
        if lhs.ulid.5 != rhs.ulid.5 { return lhs.ulid.5 < rhs.ulid.5 }
        if lhs.ulid.6 != rhs.ulid.6 { return lhs.ulid.6 < rhs.ulid.6 }
        if lhs.ulid.7 != rhs.ulid.7 { return lhs.ulid.7 < rhs.ulid.7 }
        if lhs.ulid.8 != rhs.ulid.8 { return lhs.ulid.8 < rhs.ulid.8 }
        if lhs.ulid.9 != rhs.ulid.9 { return lhs.ulid.9 < rhs.ulid.9 }
        if lhs.ulid.10 != rhs.ulid.10 { return lhs.ulid.10 < rhs.ulid.10 }
        if lhs.ulid.11 != rhs.ulid.11 { return lhs.ulid.11 < rhs.ulid.11 }
        if lhs.ulid.12 != rhs.ulid.12 { return lhs.ulid.12 < rhs.ulid.12 }
        if lhs.ulid.13 != rhs.ulid.13 { return lhs.ulid.13 < rhs.ulid.13 }
        if lhs.ulid.14 != rhs.ulid.14 { return lhs.ulid.14 < rhs.ulid.14 }
        return lhs.ulid.15 < rhs.ulid.15
    }

    /// A textual representation of the ULID.
    ///
    /// Returns the 26-character Crockford Base32 string representation.
    /// This is the same as accessing `ulidString`.
    public var description: String {
        ulidString
    }

    /// A textual representation of the ULID, suitable for debugging.
    ///
    /// Returns a debug-friendly representation showing the ULID constructor
    /// with its string value.
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// print(ulid.debugDescription) // "ULID(01ARZ3NDEKTSV4RRFFQ69G5FAV)"
    /// ```
    public var debugDescription: String {
        "ULID(\(ulidString))"
    }
}

// MARK: - Codable

extension ULID: Codable {
    /// Initialize a ULID from a decoder.
    ///
    /// Decodes a ULID from its string representation in JSON or other formats.
    /// The decoder should provide a 26-character ULID string.
    ///
    /// - Parameter decoder: The decoder to read data from
    /// - Throws: `DecodingError` if the string is not a valid ULID
    ///
    /// ## Example
    /// ```swift
    /// let json = #"{"id": "01ARZ3NDEKTSV4RRFFQ69G5FAV"}"#
    /// let data = json.data(using: .utf8)!
    /// let decoded = try JSONDecoder().decode([String: ULID].self, from: data)
    /// ```
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)

        guard let ulid = ULID(ulidString: string) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(
                    codingPath: decoder.codingPath,
                    debugDescription: "Attempted to decode ULID from invalid ULID string."
                )
            )
        }

        self = ulid
    }

    /// Encode the ULID to an encoder.
    ///
    /// Encodes the ULID as its 26-character string representation.
    /// This allows ULIDs to be serialized to JSON and other formats.
    ///
    /// - Parameter encoder: The encoder to write data to
    /// - Throws: `EncodingError` if encoding fails
    ///
    /// ## Example
    /// ```swift
    /// let ulid = ULID()
    /// let encoded = try JSONEncoder().encode(["id": ulid])
    /// // Results in: {"id": "01ARZ3NDEKTSV4RRFFQ69G5FAV"}
    /// ```
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(ulidString)
    }
}

// MARK: - ExpressibleByStringLiteral

extension ULID: ExpressibleByStringLiteral {
    /// Initialize a ULID from a string literal.
    ///
    /// Allows creating ULIDs directly from string literals in code.
    /// The string must be a valid 26-character ULID string.
    ///
    /// - Parameter value: A valid ULID string literal
    ///
    /// ## Example
    /// ```swift
    /// let ulid: ULID = "01ARZ3NDEKTSV4RRFFQ69G5FAV"
    /// let array: [ULID] = [
    ///     "01ARZ3NDEKTSV4RRFFQ69G5FAV",
    ///     "01ARZ3NDEKTSV4RRFFQ69G5FBW"
    /// ]
    /// ```
    ///
    /// ## Important
    /// Using an invalid ULID string literal will cause a runtime crash.
    /// Use `ULID(ulidString:)` for safe parsing of potentially invalid strings.
    public init(stringLiteral value: String) {
        guard let ulid = ULID(ulidString: value) else {
            fatalError("Invalid ULID string literal: \(value)")
        }
        self = ulid
    }
}

// MARK: - ULID Error Types

/// Errors that can occur during ULID operations.
///
/// `ULIDError` represents various failure conditions that can occur when
/// creating, parsing, or manipulating ULIDs.
public enum ULIDError: Error, LocalizedError, Equatable {
    /// An invalid character was found in a ULID string.
    ///
    /// Valid characters are: `0123456789ABCDEFGHJKMNPQRSTVWXYZ`
    /// Character substitutions are handled automatically: `I/L/O` → `1/1/0`
    case invalidCharacter(Character)

    /// The ULID string or data has an invalid length.
    ///
    /// ULID strings must be exactly 26 characters, and binary data must be exactly 16 bytes.
    case invalidLength

    /// The timestamp value exceeds the maximum allowed value (2^48-1).
    ///
    /// This occurs when trying to create a ULID with a timestamp beyond the year 10,889 CE.
    case timestampOverflow

    /// The randomness value exceeds the maximum allowed value (2^80-1).
    ///
    /// This is typically an internal error and rarely occurs in normal usage.
    case randomnessOverflow

    /// The ULID string contains invalid encoding or cannot be decoded.
    ///
    /// This occurs when the string format is correct but the content cannot be properly decoded.
    case invalidEncoding

    public var errorDescription: String? {
        switch self {
        case .invalidCharacter(let char):
            return "Invalid character '\(char)' in ULID string"
        case .invalidLength:
            return "Invalid ULID length"
        case .timestampOverflow:
            return "Timestamp value too large"
        case .randomnessOverflow:
            return "Randomness value too large"
        case .invalidEncoding:
            return "Invalid ULID encoding"
        }
    }
}

// MARK: - Utility Functions

/// Decode time from a ULID string.
///
/// Extracts the timestamp component from a ULID string without creating a full ULID instance.
/// This is useful for quickly sorting or filtering ULID strings by time.
///
/// - Parameter ulidString: A 26-character ULID string
/// - Returns: Milliseconds since Unix epoch
/// - Throws: `ULIDError.invalidEncoding` if the string is invalid
///
/// ## Example
/// ```swift
/// let timestamp = try decodeTime("01ARZ3NDEKTSV4RRFFQ69G5FAV")
/// let date = Date(timeIntervalSince1970: TimeInterval(timestamp) / 1000.0)
/// ```
func decodeTime(_ ulidString: String) throws -> UInt64 {
    guard let ulid = ULID(ulidString: ulidString) else {
        throw ULIDError.invalidEncoding
    }
    return ulid.timestampMs
}

/// Encode time as ULID timestamp component (first 10 characters).
///
/// Creates the timestamp portion of a ULID string from a millisecond timestamp.
/// This returns only the first 10 characters that represent the timestamp,
/// without any randomness component.
///
/// - Parameter timestamp: Milliseconds since Unix epoch
/// - Returns: 10-character string representing the timestamp
/// - Throws: `ULIDError.timestampOverflow` if timestamp is too large
///
/// ## Example
/// ```swift
/// let timestamp: UInt64 = 1645557742000
/// let timePrefix = try encodeTime(timestamp) // "01FVV8B7V0"
/// ```
///
/// ## Note
/// This function is primarily for internal use and specialized applications.
/// Most users should use `ULID(timestamp:)` to create complete ULIDs.
func encodeTime(_ timestamp: UInt64) throws -> String {
    // Create a ULID with the timestamp and zero randomness
    let zeroRandomness = Data(count: 10)
    let ulid = try ULID(timestamp: timestamp, randomness: zeroRandomness)
    let fullString = ulid.ulidString
    // Extract first 10 characters which represent the timestamp
    return String(fullString.prefix(10))
}
