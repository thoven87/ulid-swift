//
//  CrockfordBase32.swift
//  ulid-swift
//
//  Created by Stevenson Michel on 11/19/24.
//
// Crockford's Base32 encoding utilities for ULID
//
// Crockford's Base32 uses the alphabet: 0123456789ABCDEFGHJKMNPQRSTVWXYZ
// It excludes I, L, O, U to avoid confusion and is case-insensitive.

import Foundation

/// Internal Crockford's Base32 implementation for ULID
/// Internal Crockford Base32 encoding/decoding utilities.
///
/// This implementation follows Douglas Crockford's Base32 specification with:
/// - 32-character alphabet: `0123456789ABCDEFGHJKMNPQRSTVWXYZ`
/// - Excludes: `I`, `L`, `O`, `U` (to avoid confusion)
/// - Case insensitive decoding
/// - Character substitution: `I/L` → `1`, `O` → `0`
/// - No padding required for ULID use cases
///
/// Used internally by ULID for string encoding/decoding.
internal enum CrockfordBase32 {

    // MARK: - Constants

    /// Crockford's Base32 alphabet (excludes I, L, O, U)
    private static let alphabet = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

    /// Encoding lookup table for fast character mapping
    internal static let encodingTable: [UInt8] = Array(alphabet.utf8)

    /// Decoding lookup table (256 entries for fast ASCII lookup)
    /// Supports case-insensitive decoding and character substitutions
    internal static let decodingTable: [UInt8] = [
        // 0     1     2     3     4     5     6     7     8     9     a     b     c     d     e     f
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // 0
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // 1
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // 2
        0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // 3
        0xff, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x01, 0x12, 0x13, 0x01, 0x14, 0x15,
        0x00,  // 4
        0x16, 0x17, 0x18, 0x19, 0x1a, 0xff, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f, 0xff, 0xff, 0xff, 0xff,
        0xff,  // 5
        0xff, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x10, 0x11, 0x01, 0x12, 0x13, 0x01, 0x14, 0x15,
        0x00,  // 6
        0x16, 0x17, 0x18, 0x19, 0x1a, 0xff, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f, 0xff, 0xff, 0xff, 0xff,
        0xff,  // 7
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // 8
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // 9
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // a
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // b
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // c
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // d
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // e
        0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff,
        0xff,  // f
    ]

    // MARK: - Private Encoding (unused by ULID)

    /// Encode data to Crockford Base32 string (unused - kept for completeness)
    /// - Parameter data: The data to encode
    /// - Returns: Base32 encoded string
    private static func encode(_ data: Data) -> String {
        guard !data.isEmpty else { return "" }

        return data.withUnsafeBytes { bytes in
            let src = bytes.bindMemory(to: UInt8.self)
            var srcOffset = 0
            var srcRemaining = src.count

            // Calculate output length without padding
            let outputLength = (src.count * 8 + 4) / 5
            var result = ""
            result.reserveCapacity(outputLength)

            // Process in chunks of 5 bytes (40 bits) -> 8 characters
            while srcRemaining > 0 {
                // Initialize work buffer for current chunk
                var work = [UInt8](repeating: 0, count: 8)

                // Process bytes into 5-bit groups
                switch srcRemaining {
                case let n where n >= 5:
                    // Full 5-byte chunk
                    work[7] = src[srcOffset + 4] & 0x1F
                    work[6] = src[srcOffset + 4] >> 5
                    fallthrough
                case 4:
                    work[6] |= (src[srcOffset + 3] << 3) & 0x1F
                    work[5] = (src[srcOffset + 3] >> 2) & 0x1F
                    work[4] = src[srcOffset + 3] >> 7
                    fallthrough
                case 3:
                    work[4] |= (src[srcOffset + 2] << 1) & 0x1F
                    work[3] = (src[srcOffset + 2] >> 4) & 0x1F
                    fallthrough
                case 2:
                    work[3] |= (src[srcOffset + 1] << 4) & 0x1F
                    work[2] = (src[srcOffset + 1] >> 1) & 0x1F
                    work[1] = src[srcOffset + 1] >> 6
                    fallthrough
                case 1:
                    work[1] |= (src[srcOffset] << 2) & 0x1F
                    work[0] = (src[srcOffset] >> 3) & 0x1F
                default:
                    break
                }

                // Determine how many characters to output for this chunk
                let outputCount: Int
                if srcRemaining < 5 {
                    // For partial chunks, output only necessary characters
                    switch srcRemaining {
                    case 1: outputCount = 2
                    case 2: outputCount = 4
                    case 3: outputCount = 5
                    case 4: outputCount = 7
                    default: outputCount = 8
                    }
                } else {
                    outputCount = 8
                }

                // Convert to characters
                for i in 0..<outputCount {
                    let index = Int(work[i])
                    result.append(Character(UnicodeScalar(UInt32(encodingTable[index]))!))
                }

                // Move to next chunk
                let consumed = min(5, srcRemaining)
                srcOffset += consumed
                srcRemaining -= consumed

                if consumed < 5 {
                    break
                }
            }

            return result
        }
    }

    /// Encode a single UInt64 value to Base32 string with specific length (unused)
    /// - Parameters:
    ///   - value: The value to encode
    ///   - length: Desired output length
    /// - Returns: Base32 encoded string padded to specified length
    private static func encode(_ value: UInt64, length: Int) -> String {
        var result = ""
        result.reserveCapacity(length)

        var remaining = value
        for _ in 0..<length {
            let index = Int(remaining & 0x1F)
            result = String(Character(UnicodeScalar(UInt32(encodingTable[index]))!)) + result
            remaining >>= 5
        }

        return result
    }

    // MARK: - Private Decoding (unused by ULID)

    /// Decode Crockford Base32 string to data (unused - kept for completeness)
    /// - Parameter string: The Base32 string to decode
    /// - Returns: Decoded data
    /// - Throws: `CrockfordBase32Error` for invalid input
    private static func decode(_ string: String) throws -> Data {
        var base32String = string.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove padding if present
        if base32String.last == "=", let index = base32String.lastIndex(where: { $0 != "=" }) {
            base32String = String(base32String[...index])
        }

        guard !base32String.isEmpty else { return Data() }

        let src = base32String.utf8
        guard [0, 2, 4, 5, 7].contains(src.count % 8) else {
            throw CrockfordBase32Error.invalidLength
        }

        var srcleft = src.count
        var srci = 0

        let dstlen = src.count * 5 / 8
        let dst = UnsafeMutablePointer<UInt8>.allocate(capacity: dstlen)
        var dsti = 0
        defer { dst.deallocate() }

        let work = UnsafeMutablePointer<UInt8>.allocate(capacity: 8)
        defer { work.deallocate() }

        while srcleft > 0 {
            let worklen = Swift.min(8, srcleft)
            for i in 0..<worklen {
                let charIndex = src.index(src.startIndex, offsetBy: srci + i)
                work[i] = decodingTable[Int(src[charIndex])]
                if work[i] == 0xff {
                    let char = Character(UnicodeScalar(src[charIndex]))
                    throw CrockfordBase32Error.invalidCharacter(char)
                }
            }

            switch worklen {
            case 8:
                dst[dsti + 4] = (work[6] << 5) | (work[7])
                fallthrough
            case 7:
                dst[dsti + 3] = (work[4] << 7) | (work[5] << 2) | (work[6] >> 3)
                fallthrough
            case 5:
                dst[dsti + 2] = (work[3] << 4) | (work[4] >> 1)
                fallthrough
            case 4:
                dst[dsti + 1] = (work[1] << 6) | (work[2] << 1) | (work[3] >> 4)
                fallthrough
            case 2:
                dst[dsti + 0] = (work[0] << 3) | (work[1] >> 2)
            default:
                break
            }

            srci += 8
            srcleft -= 8
            dsti += 5
        }

        return Data(bytes: dst, count: dstlen)
    }

    /// Decode Base32 string to UInt64 value (unused)
    /// - Parameter string: The Base32 string to decode
    /// - Returns: Decoded UInt64 value
    /// - Throws: `CrockfordBase32Error` for invalid input
    private static func decodeToUInt64(_ string: String) throws -> UInt64 {
        let cleaned = string.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return 0 }

        var result: UInt64 = 0

        for char in cleaned {
            guard let ascii = char.asciiValue else {
                throw CrockfordBase32Error.invalidCharacter(char)
            }

            let value = decodingTable[Int(ascii)]
            guard value != 0xFF else {
                throw CrockfordBase32Error.invalidCharacter(char)
            }

            // Check for overflow
            let (newResult, overflow) = result.multipliedReportingOverflow(by: 32)
            guard !overflow else {
                throw CrockfordBase32Error.overflow
            }

            let (finalResult, addOverflow) = newResult.addingReportingOverflow(UInt64(value))
            guard !addOverflow else {
                throw CrockfordBase32Error.overflow
            }

            result = finalResult
        }

        return result
    }

    // MARK: - Private Validation (unused by ULID)

    /// Check if string contains only valid Crockford Base32 characters (unused)
    /// - Parameter string: String to validate
    /// - Returns: True if valid, false otherwise
    private static func isValid(_ string: String) -> Bool {
        let cleaned = string.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)

        for char in cleaned {
            guard let ascii = char.asciiValue else { return false }
            if decodingTable[Int(ascii)] == 0xFF { return false }
        }

        return true
    }

    /// Normalize a Base32 string by fixing common mistakes (unused)
    /// - Parameter string: String to normalize
    /// - Returns: Normalized string
    /// - Throws: `CrockfordBase32Error` for invalid characters that can't be fixed
    private static func normalize(_ string: String) throws -> String {
        var result = ""
        result.reserveCapacity(string.count)

        for char in string.trimmingCharacters(in: .whitespacesAndNewlines) {
            let upperChar = char.uppercased().first!

            guard let ascii = upperChar.asciiValue else {
                throw CrockfordBase32Error.invalidCharacter(char)
            }

            let value = decodingTable[Int(ascii)]
            guard value != 0xFF else {
                throw CrockfordBase32Error.invalidCharacter(char)
            }

            // Convert back to canonical character
            result.append(Character(UnicodeScalar(UInt32(encodingTable[Int(value)]))!))
        }

        return result
    }
}

// MARK: - Error Types

/// Errors that can occur during Crockford Base32 operations.
///
/// These errors are thrown during encoding/decoding operations when
/// invalid input is encountered.
internal enum CrockfordBase32Error: Error, LocalizedError, Equatable {
    case invalidCharacter(Character)
    case invalidLength
    case overflow

    var errorDescription: String? {
        switch self {
        case .invalidCharacter(let char):
            return "Invalid character '\(char)' in Base32 string"
        case .invalidLength:
            return "Invalid Base32 string length"
        case .overflow:
            return "Value too large for Base32 encoding"
        }
    }
}

// MARK: - Data Extensions

extension Data {

    /// Decode Crockford's Base32 string to Data.
    ///
    /// Creates `Data` from a Crockford Base32 encoded string. Supports case-insensitive
    /// decoding and automatic character substitutions (I/L→1, O→0). Handles optional
    /// padding removal automatically.
    ///
    /// - Parameters:
    ///   - base32String: The Base32 encoded string to decode
    ///   - table: Decoding table to use (defaults to Crockford's table)
    /// - Returns: Decoded data, or `nil` if the string is invalid
    ///
    /// ## Example
    /// ```swift
    /// let data = Data(base32Encoded: "91JPRV3F5GG7EVVJDHJ22")
    /// ```
    init?(base32Encoded base32String: String, using table: [UInt8] = CrockfordBase32.decodingTable) {
        var base32String = base32String
        if base32String.last == "=", let index = base32String.lastIndex(where: { $0 != "=" }) {
            base32String = String(base32String[...index])
        }

        let src = base32String.utf8
        guard [0, 2, 4, 5, 7].contains(src.count % 8) else {
            return nil
        }
        var srcleft = src.count
        var srci = 0

        let dstlen = src.count * 5 / 8
        let dst = UnsafeMutablePointer<UInt8>.allocate(capacity: dstlen)
        var dsti = 0
        defer { dst.deallocate() }

        let work = UnsafeMutablePointer<UInt8>.allocate(capacity: 8)
        defer { work.deallocate() }

        while srcleft > 0 {
            let worklen = Swift.min(8, srcleft)
            for i in 0..<worklen {
                work[i] = table[Int(src[src.index(src.startIndex, offsetBy: srci + i)])]
                if work[i] == 0xff {
                    return nil
                }
            }

            switch worklen {
            case 8:
                dst[dsti + 4] = (work[6] << 5) | (work[7])
                fallthrough
            case 7:
                dst[dsti + 3] = (work[4] << 7) | (work[5] << 2) | (work[6] >> 3)
                fallthrough
            case 5:
                dst[dsti + 2] = (work[3] << 4) | (work[4] >> 1)
                fallthrough
            case 4:
                dst[dsti + 1] = (work[1] << 6) | (work[2] << 1) | (work[3] >> 4)
                fallthrough
            case 2:
                dst[dsti + 0] = (work[0] << 3) | (work[1] >> 2)
            default:
                break
            }

            srci += 8
            srcleft -= 8
            dsti += 5
        }

        self = Data(bytes: dst, count: dstlen)
    }

    /// Encode Data as Crockford's Base32 string.
    ///
    /// Encodes the data using Crockford's Base32 alphabet. The resulting string
    /// is URL-safe, case-insensitive, and human-readable.
    ///
    /// - Parameters:
    ///   - padding: Whether to include padding characters (defaults to true)
    ///   - table: Encoding table to use (defaults to Crockford's table)
    /// - Returns: Base32 encoded string
    ///
    /// ## Example
    /// ```swift
    /// let data = "Hello".data(using: .utf8)!
    /// let encoded = data.base32EncodedString() // "91JPRV3F41"
    /// ```
    func base32EncodedString(
        padding: Bool = true,
        using table: [UInt8] = CrockfordBase32.encodingTable
    ) -> String {
        self.withUnsafeBytes { (src: UnsafeRawBufferPointer) -> String in
            var srcleft = src.count
            var srci = 0

            let dstlen: Int
            if padding {
                dstlen = (src.count + 4) / 5 * 8
            } else {
                dstlen = (src.count * 8 + 4) / 5
            }
            var dstleft = dstlen
            let dst = UnsafeMutablePointer<UInt8>.allocate(capacity: dstlen + 1)
            var dstp = dst
            defer { dst.deallocate() }

            let work = UnsafeMutablePointer<UInt8>.allocate(capacity: 8)
            work.initialize(repeating: 0, count: 8)
            defer { work.deallocate() }

            while srcleft > 0 {
                switch srcleft {
                case _ where 5 <= srcleft:
                    work[7] = src[srci + 4]
                    work[6] = src[srci + 4] >> 5
                    fallthrough
                case 4:
                    work[6] |= src[srci + 3] << 3
                    work[5] = src[srci + 3] >> 2
                    work[4] = src[srci + 3] >> 7
                    fallthrough
                case 3:
                    work[4] |= src[srci + 2] << 1
                    work[3] = src[srci + 2] >> 4
                    fallthrough
                case 2:
                    work[3] |= src[srci + 1] << 4
                    work[2] = src[srci + 1] >> 1
                    work[1] = src[srci + 1] >> 6
                    fallthrough
                case 1:
                    work[1] |= src[srci + 0] << 2
                    work[0] = src[srci + 0] >> 3
                default:
                    break
                }

                for i in 0..<Swift.min(8, dstleft) {
                    dstp[i] = table[Int(work[i] & 0x1f)]
                }

                if srcleft < 5 {
                    if padding {
                        switch srcleft {
                        case 1:
                            dstp[2] = 0x3d
                            dstp[3] = 0x3d
                            fallthrough
                        case 2:
                            dstp[4] = 0x3d
                            fallthrough
                        case 3:
                            dstp[5] = 0x3d
                            dstp[6] = 0x3d
                            fallthrough
                        case 4:
                            dstp[7] = 0x3d
                        default:
                            break
                        }
                    }
                    break
                }

                srci += 5
                srcleft -= 5
                dstp += 8
                dstleft -= 8
            }

            dst[dstlen] = 0
            return String(cString: dst)
        }
    }
}
