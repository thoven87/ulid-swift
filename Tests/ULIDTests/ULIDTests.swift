//
//  ULIDTests.swift
//  ulid-swift
//
//  Created by Stevenson Michel on 11/19/24.
//

import Foundation
import Testing

@testable import ULID

struct ULIDTests {

    // MARK: - Basic Generation Tests

    @Test("ULID generation produces valid format")
    func testULIDGeneration() async throws {
        let ulid = ULID()
        let ulidString = ulid.ulidString

        // Should be 26 characters
        #expect(ulidString.count == 26)

        // Should contain only valid Crockford Base32 characters
        let validChars = Set("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
        for char in ulidString {
            #expect(validChars.contains(char))
        }
    }

    @Test("ULID generates unique values")
    func testULIDUniqueness() async throws {
        let ulids = (0..<1000).map { _ in ULID() }
        let uniqueULIDs = Set(ulids)

        #expect(uniqueULIDs.count == 1000)
    }

    @Test("ULID generation at specific time")
    func testULIDGenerationAtSpecificTime() async throws {
        let date = Date(timeIntervalSince1970: 1_645_557_742)  // 2022-02-22 19:22:22 UTC
        let ulid = ULID(timestamp: date)
        let timestamp = ulid.timestampMs

        #expect(timestamp == 1_645_557_742_000)  // Should be in milliseconds
        #expect(ulid.date.timeIntervalSince1970 == 1645557742.0)
    }

    // MARK: - String Encoding/Decoding Tests

    @Test("ULID string encoding and decoding roundtrip")
    func testStringRoundtrip() async throws {
        let original = ULID()
        let encoded = original.ulidString
        let decoded = ULID(ulidString: encoded)!

        #expect(original == decoded)
    }

    @Test("ULID decoding from known string")
    func testDecodingKnownString() async throws {
        // Test vector from ULID spec
        let ulidString = "01ARZ3NDEKTSV4RRFFQ69G5FAV"
        let ulid = ULID(ulidString: ulidString)!

        #expect(ulid.ulidString == ulidString)
    }

    @Test("ULID decoding handles case insensitivity")
    func testCaseInsensitivity() async throws {
        let upperCase = "01ARZ3NDEKTSV4RRFFQ69G5FAV"
        let lowerCase = "01arz3ndektsv4rrffq69g5fav"

        let ulidUpper = ULID(ulidString: upperCase)!
        let ulidLower = ULID(ulidString: lowerCase)!

        #expect(ulidUpper == ulidLower)
    }

    @Test("ULID decoding rejects invalid characters")
    func testInvalidCharacters() async throws {
        let invalidStrings = [
            "01ARZ3NDEKTSV4RRFFQ69G5FUV",  // Contains 'U'
            "01ARZ3NDEKTSV4RRFFQ69G5F@V",  // Contains '@'
            "01ARZ3NDEKTSV4RRFFQ69G5F$V",  // Contains '$'
        ]

        for invalidString in invalidStrings {
            #expect(ULID(ulidString: invalidString) == nil)
        }

        // Test that I, L, O are valid and get substituted per Crockford Base32 spec
        let validWithSubstitutions = [
            "01ARZ3NDEKTSV4RRFFQ69G5FIV",  // Contains 'I' -> gets substituted to '1'
            "01ARZ3NDEKTSV4RRFFQ69G5FLV",  // Contains 'L' -> gets substituted to '1'
            "01ARZ3NDEKTSV4RRFFQ69G5FOV",  // Contains 'O' -> gets substituted to '0'
        ]

        for validString in validWithSubstitutions {
            let ulid = ULID(ulidString: validString)
            #expect(ulid != nil)  // Should be valid due to substitution rules
        }
    }

    @Test("ULID decoding rejects invalid length")
    func testInvalidLength() async throws {
        let shortString = "01ARZ3NDEKTSV4RRF"
        let longString = "01ARZ3NDEKTSV4RRFFQ69G5FAVEXTRA"

        #expect(ULID(ulidString: shortString) == nil)

        #expect(ULID(ulidString: longString) == nil)
    }

    // MARK: - Monotonic Generation Tests

    @Test("ULIDs with same timestamp are unique")
    func testULIDUniquenessAtSameTime() async throws {
        let date = Date()
        let ulids = (0..<100).map { _ in ULID(timestamp: date) }

        // All should have same timestamp
        for ulid in ulids {
            #expect(ulid.timestampMs == UInt64(date.timeIntervalSince1970 * 1000))
        }

        // Should all be unique despite same timestamp
        let uniqueULIDs = Set(ulids)
        #expect(uniqueULIDs.count == 100)
    }

    @Test("ULIDs maintain time progression")
    func testULIDTimeProgression() async throws {
        let date1 = Date(timeIntervalSince1970: 1000)
        let date2 = Date(timeIntervalSince1970: 1001)

        let ulid1 = ULID(timestamp: date1)
        let ulid2 = ULID(timestamp: date2)

        #expect(ulid1 < ulid2)
        #expect(ulid1.timestamp < ulid2.timestamp)
    }

    // MARK: - Comparison and Sorting Tests

    @Test("ULIDs are lexicographically sortable")
    func testLexicographicSorting() async throws {
        let dates = [
            Date(timeIntervalSince1970: 1000),
            Date(timeIntervalSince1970: 2000),
            Date(timeIntervalSince1970: 3000),
        ]

        let ulids = dates.map { ULID(timestamp: $0) }
        let sortedULIDs = ulids.sorted()
        let sortedStrings = ulids.map { $0.ulidString }.sorted()

        // ULIDs sorted by value should match ULIDs sorted by string
        for i in 0..<ulids.count {
            #expect(sortedULIDs[i].ulidString == sortedStrings[i])
        }
    }

    @Test("ULID comparison works correctly")
    func testComparison() async throws {
        let date1 = Date(timeIntervalSince1970: 1000)
        let date2 = Date(timeIntervalSince1970: 2000)

        let ulid1 = ULID(timestamp: date1)
        let ulid2 = ULID(timestamp: date2)

        #expect(ulid1 < ulid2)
        #expect(ulid1 != ulid2)
        #expect(ulid1 == ulid1)
    }

    // MARK: - UUID Conversion Tests

    @Test("ULID to UUID conversion")
    func testUUIDConversion() async throws {
        let ulid = ULID()
        let uuid = ulid.uuid
        let convertedBack = ULID(uuid: uuid)

        #expect(ulid == convertedBack)
    }

    // MARK: - UUID v7 Tests

    @Test("UUID v7 generation")
    func testUUIDv7Generation() async throws {
        let uuid = UUID(version7: ())
        let uuidString = uuid.uuidString

        // Should have proper UUID format
        #expect(uuidString.count == 36)
        #expect(uuidString.filter { $0 == "-" }.count == 4)

        // Version should be 7 (13th hex digit)
        let versionIndex = uuidString.index(uuidString.startIndex, offsetBy: 14)
        #expect(uuidString[versionIndex] == "7")
    }

    @Test("ULID to UUID v7 conversion")
    func testULIDToUUIDv7Conversion() async throws {
        let date = Date(timeIntervalSince1970: 1_645_557_742)  // Known timestamp
        let ulid = ULID(timestamp: date)
        let uuidv7 = ulid.uuidv7

        // Convert back to ULID
        let convertedULID = ULID(uuidv7: uuidv7)
        #expect(convertedULID != nil)
        #expect(convertedULID!.timestamp == ulid.timestamp)
    }

    // MARK: - Component Extraction Tests

    @Test("Timestamp extraction")
    func testTimestampExtraction() async throws {
        let timestamp: UInt64 = 1_645_557_742_000
        let ulid = try ULID(timestamp: timestamp, randomness: (0x1234, 0x5678_9ABC_DEF0_1234))

        #expect(ulid.timestampMs == timestamp)
        #expect(ulid.date == Date(timeIntervalSince1970: 1645557742.0))
    }

    @Test("Randomness extraction")
    func testRandomnessExtraction() async throws {
        let randomness: (UInt16, UInt64) = (0x1234, 0x5678_9ABC_DEF0_1234)
        let ulid = try ULID(timestamp: 1000, randomness: randomness)

        #expect(ulid.randomness.0 == randomness.0)
        #expect(ulid.randomness.1 == randomness.1)
    }

    // MARK: - Error Handling Tests

    @Test("Timestamp overflow handling")
    func testTimestampOverflow() async throws {
        let invalidTimestamp: UInt64 = ULID.maxTimestamp + 1

        #expect(throws: ULIDError.timestampOverflow) {
            try ULID(timestamp: invalidTimestamp, randomness: (0, 0))
        }
    }

    // MARK: - Utility Function Tests

    @Test("Global utility functions")
    func testUtilityFunctions() async throws {
        let generatedULID = ULID()
        #expect(generatedULID.ulidString.count == 26)

        let date = Date()
        let timedULID = ULID(timestamp: date)
        #expect(abs(timedULID.date.timeIntervalSince1970 - date.timeIntervalSince1970) < 0.001)

        let generatedUUIDv7 = UUID(version7: ())
        let uuidString = generatedUUIDv7.uuidString
        let versionIndex = uuidString.index(uuidString.startIndex, offsetBy: 14)
        #expect(uuidString[versionIndex] == "7")
    }

    @Test("Time encoding and decoding")
    func testTimeEncodingDecoding() async throws {
        let timestamp: UInt64 = 1_645_557_742_000

        // Test encodeTime
        let encodedTime = try encodeTime(timestamp)
        #expect(encodedTime.count == 10)  // First 10 characters of ULID

        // Create a full ULID with this timestamp and decode its time
        let fullULID = try ULID(timestamp: timestamp, randomness: (0, 0))
        let decodedTime = try decodeTime(fullULID.ulidString)
        #expect(decodedTime == timestamp)
    }

    // MARK: - Protocol Conformance Tests

    @Test("ULID Codable conformance")
    func testCodableConformance() async throws {
        let original = ULID()

        let encoder = JSONEncoder()
        let data = try encoder.encode(original)

        let decoder = JSONDecoder()
        let decoded = try decoder.decode(ULID.self, from: data)

        #expect(original == decoded)
    }

    @Test("ULID Hashable conformance")
    func testHashableConformance() async throws {
        let ulid1 = ULID()
        let ulid2 = ULID()

        let set: Set<ULID> = [ulid1, ulid2, ulid1]  // ulid1 added twice
        #expect(set.count == 2)  // Should only contain unique ULIDs
    }

    @Test("ULID string literal support")
    func testStringLiteralSupport() async throws {
        let ulid: ULID = "01ARZ3NDEKTSV4RRFFQ69G5FAV"
        let expected = ULID(ulidString: "01ARZ3NDEKTSV4RRFFQ69G5FAV")!

        #expect(ulid == expected)
    }

    @Test("ULID description and debug description")
    func testDescriptions() async throws {
        let ulidString = "01ARZ3NDEKTSV4RRFFQ69G5FAV"
        let ulid = ULID(ulidString: ulidString)!

        #expect(ulid.description == ulidString)
        #expect(ulid.debugDescription == "ULID(\(ulidString))")
    }

    // MARK: - Edge Case Tests

    @Test("ULID with maximum timestamp")
    func testMaxTimestamp() async throws {
        let maxTimestamp = ULID.maxTimestamp
        let ulid = try ULID(timestamp: maxTimestamp, randomness: (0, 0))

        #expect(ulid.timestampMs == maxTimestamp)
    }

    @Test("ULID with zero timestamp")
    func testZeroTimestamp() async throws {
        let ulid = try ULID(timestamp: 0, randomness: (0, 0))

        #expect(ulid.timestampMs == 0)
        #expect(ulid.date == Date(timeIntervalSince1970: 0))
    }

    @Test("ULID with maximum randomness")
    func testMaxRandomness() async throws {
        let maxRandomness = (ULID.maxRandomnessHigh, ULID.maxRandomnessLow)
        let ulid = try ULID(timestamp: 1000, randomness: maxRandomness)

        #expect(ulid.randomness.0 == maxRandomness.0)
        #expect(ulid.randomness.1 == maxRandomness.1)
    }

    // MARK: - Integration Tests

    @Test("ULID integration with Foundation types")
    func testFoundationIntegration() async throws {
        let ulids = (0..<100).map { _ in ULID() }

        // Test with Array
        let sortedULIDs = ulids.sorted()
        for i in 1..<sortedULIDs.count {
            #expect(sortedULIDs[i - 1] <= sortedULIDs[i])
        }

        // Test with Set
        let ulidSet = Set(ulids)
        #expect(ulidSet.count == ulids.count)  // All should be unique

        // Test with Dictionary
        let ulidDict = Dictionary(uniqueKeysWithValues: ulids.enumerated().map { ($1, $0) })
        #expect(ulidDict.count == ulids.count)
    }

    // MARK: - Performance Tests

    @Test("ULID generation performance is reasonable")
    func testGenerationPerformance() async throws {
        let startTime = Date()

        for _ in 0..<1000 {
            _ = ULID()
        }

        let endTime = Date()
        let duration = endTime.timeIntervalSince(startTime)

        // Should be able to generate 1,000 ULIDs in reasonable time
        #expect(duration < 1.0)
    }

    @Test("Monotonic generation performance is reasonable")
    func testULIDGenerationPerformance() async throws {
        let startTime = Date()

        for _ in 0..<1000 {
            _ = ULID()
        }

        let endTime = Date()
        let duration = endTime.timeIntervalSince(startTime)

        #expect(duration < 1.0)  // Should complete in less than 1 second
    }
}
