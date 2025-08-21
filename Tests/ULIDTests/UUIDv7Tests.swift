//
//  UUIDv7Tests.swift
//  ulid-swift
//
//  Created by Stevenson Michel on 11/19/24.
//

import Foundation
import Testing

@testable import ULID

struct UUIDv7Tests {

    // MARK: - Basic Generation Tests

    @Test("UUID v7 generation produces valid format")
    func testUUIDv7Generation() throws {
        let uuid = UUID(version7: ())
        let uuidString = uuid.uuidString

        // Should have proper UUID format
        #expect(uuidString.count == 36)
        #expect(uuidString.filter { $0 == "-" }.count == 4)

        // Version should be 7 (13th hex digit)
        let versionIndex = uuidString.index(uuidString.startIndex, offsetBy: 14)
        #expect(uuidString[versionIndex] == "7")

        // Should be version 7
        #expect(uuid.isVersion7)
    }

    @Test("UUID v7 generates unique values")
    func testUUIDv7Uniqueness() throws {
        let uuids = (0..<1000).map { _ in UUID(version7: ()) }
        let uniqueUUIDs = Set(uuids)

        #expect(uniqueUUIDs.count == 1000)
    }

    @Test("UUID v7 generation with timestamp")
    func testUUIDv7GenerationWithTimestamp() throws {
        let timestampMs: UInt64 = 1_645_557_742_000  // 2022-02-22 19:22:22 UTC
        let uuid = UUID(version7Timestamp: timestampMs)

        let extractedTimestamp = uuid.version7Timestamp
        #expect(extractedTimestamp == timestampMs)

        #expect(uuid.isVersion7)
    }

    // MARK: - Validation Tests

    @Test("UUID v7 validation correctly identifies version 7")
    func testUUIDv7Validation() throws {
        let uuid7 = UUID(version7: ())
        #expect(uuid7.isVersion7)

        // Create a non-v7 UUID for comparison
        let regularUUID = UUID()
        #expect(!regularUUID.isVersion7)
    }

    @Test("UUID v7 validation rejects other versions")
    func testUUIDv7ValidationRejectsOthers() throws {
        // Test with known UUID v4 string
        let uuidv4 = UUID(uuidString: "6ba7b810-9dad-11d1-80b4-00c04fd430c8")!
        #expect(!uuidv4.isVersion7)
    }

    // MARK: - Timestamp Extraction Tests

    @Test("UUID v7 timestamp extraction")
    func testTimestampExtraction() throws {
        let timestampMs: UInt64 = 1_645_557_742_000
        let uuid = UUID(version7Timestamp: timestampMs)

        let extracted = uuid.version7Timestamp
        #expect(extracted == timestampMs)

        // Non-v7 UUID should return nil
        let regularUUID = UUID()
        #expect(regularUUID.version7Timestamp == nil)
    }

    @Test("UUID v7 date extraction")
    func testDateExtraction() throws {
        let originalDate = Date(timeIntervalSince1970: 1_645_557_742)
        let timestampMs = UInt64(originalDate.timeIntervalSince1970 * 1000)
        let uuid = UUID(version7Timestamp: timestampMs)

        let extractedDate = uuid.version7Date
        #expect(extractedDate != nil)
        #expect(
            abs(extractedDate!.timeIntervalSince1970 - originalDate.timeIntervalSince1970)
                < 0.001
        )
    }

    // MARK: - Chronological Order Tests

    @Test("UUID v7 maintains chronological order")
    func testChronologicalOrder() throws {
        let dates = [
            Date(timeIntervalSince1970: 1000),
            Date(timeIntervalSince1970: 2000),
            Date(timeIntervalSince1970: 3000),
        ]

        let uuids = dates.map { date in
            UUID(version7Timestamp: UInt64(date.timeIntervalSince1970 * 1000))
        }

        // UUIDs should be in chronological order
        for i in 1..<uuids.count {
            #expect(uuids[i - 1].uuidString < uuids[i].uuidString)
        }
    }

    @Test("UUID v7 lexicographic sorting matches timestamp order")
    func testLexicographicSorting() throws {
        let timestamps: [UInt64] = [
            1_000_000_000_000,
            1_500_000_000_000,
            2_000_000_000_000,
        ]

        let uuids = timestamps.map { UUID(version7Timestamp: $0) }
        let sortedUUIDs = uuids.sorted { $0.uuidString < $1.uuidString }

        // Should be in the same order
        for i in 0..<uuids.count {
            #expect(uuids[i].uuidString == sortedUUIDs[i].uuidString)
        }
    }

    // MARK: - ULID Integration Tests

    @Test("ULID to UUID v7 conversion works correctly")
    func testULIDToUUIDv7Conversion() throws {
        let ulid = ULID()
        let uuidv7 = ulid.uuidv7

        #expect(uuidv7.isVersion7)

        let ulidTimestamp = ulid.timestampMs
        let uuidTimestamp = uuidv7.version7Timestamp!

        #expect(ulidTimestamp == uuidTimestamp)
    }

    @Test("ULID to UUID v7 conversion maintains timestamp")
    func testULIDToUUIDv7ConversionMaintainsTimestamp() throws {
        let date = Date(timeIntervalSince1970: 1_645_557_742)
        let ulid = ULID(timestamp: date)
        let uuidv7 = ulid.uuidv7

        #expect(uuidv7.isVersion7)

        let ulidTimestamp = ulid.timestampMs
        let uuidTimestamp = uuidv7.version7Timestamp!

        #expect(ulidTimestamp == uuidTimestamp)
    }

    @Test("UUID v7 to ULID conversion works correctly")
    func testUUIDv7ToULIDConversion() throws {
        let originalUUID = UUID(version7: ())
        let ulid = ULID(uuidv7: originalUUID)

        #expect(ulid != nil)

        // Should preserve timestamp
        let originalTimestamp = originalUUID.version7Timestamp!
        let ulidTimestamp = ulid!.timestampMs
        #expect(originalTimestamp == ulidTimestamp)
    }

    // MARK: - Edge Cases Tests

    @Test("UUID v7 with maximum timestamp")
    func testMaxTimestamp() throws {
        let maxTimestamp: UInt64 = 0xFFFF_FFFF_FFFF  // 48-bit maximum
        let uuid = UUID(version7Timestamp: maxTimestamp)

        #expect(uuid.isVersion7)
        #expect(uuid.version7Timestamp == maxTimestamp)
    }

    @Test("UUID v7 with zero timestamp")
    func testZeroTimestamp() throws {
        let uuid = UUID(version7Timestamp: 0)

        #expect(uuid.isVersion7)
        #expect(uuid.version7Timestamp == 0)
    }

    @Test("UUID v7 handles timestamp overflow gracefully")
    func testTimestampOverflow() throws {
        let overflowTimestamp: UInt64 = 0x1FFFF_FFFF_FFFF  // > 48-bit maximum
        let uuid = UUID(version7Timestamp: overflowTimestamp)

        #expect(uuid.isVersion7)
        // Should clamp to maximum
        #expect(uuid.version7Timestamp == 0xFFFF_FFFF_FFFF)
    }

    @Test("UUID v7 handles year 2038 and beyond")
    func testYear2038AndBeyond() throws {
        // Year 2038 problem timestamp
        let year2038 = Date(timeIntervalSince1970: 2_147_483_647)
        let timestampMs = UInt64(year2038.timeIntervalSince1970 * 1000)
        let uuid2038 = UUID(version7Timestamp: timestampMs)

        #expect(uuid2038.isVersion7)
        #expect(uuid2038.version7Timestamp == timestampMs)

        // Far future timestamp
        let farFuture = Date(timeIntervalSince1970: 4_102_444_800)  // Year 2100
        let futureTimestampMs = UInt64(farFuture.timeIntervalSince1970 * 1000)
        let uuidFuture = UUID(version7Timestamp: futureTimestampMs)

        #expect(uuidFuture.isVersion7)
        #expect(uuidFuture.version7Timestamp == futureTimestampMs)
    }

    // MARK: - Foundation Compatibility Tests

    @Test("UUID v7 is compatible with standard UUID operations")
    func testStandardUUIDCompatibility() throws {
        let uuid7 = UUID(version7: ())

        // Should work with standard UUID operations
        let uuidString = uuid7.uuidString
        #expect(uuidString.count == 36)

        let parsedUUID = UUID(uuidString: uuidString)
        #expect(parsedUUID != nil)
        #expect(parsedUUID! == uuid7)

        // Should work in collections
        let uuidArray = [uuid7]
        let uuidSet: Set<UUID> = [uuid7]

        #expect(uuidArray.count == 1)
        #expect(uuidSet.count == 1)
    }

    @Test("UUID v7 format is RFC compliant")
    func testRFCCompliantFormat() throws {
        let uuid = UUID(version7: ())
        let bytes = withUnsafeBytes(of: uuid.uuid) { Array($0) }

        // Version should be 7 (bits 12-15 of time_hi_and_version)
        #expect((bytes[6] >> 4) == 7)

        // Variant should be 10 (bits 14-15 of clock_seq_hi_and_reserved)
        #expect((bytes[8] >> 6) == 0b10)
    }

    // MARK: - Performance Tests

    @Test("UUID v7 generation performance")
    func testUUIDv7GenerationPerformance() throws {
        let startTime = Date()

        for _ in 0..<10000 {
            _ = UUID(version7: ())
        }

        let duration = Date().timeIntervalSince(startTime)
        #expect(duration < 1.0)  // Should complete in less than 1 second
    }

    // MARK: - Constants Tests

    @Test("UUID v7 constants are correct")
    func testUUIDv7Constants() throws {
        let uuid = UUID(version7: ())

        // Version should be 7
        let bytes = withUnsafeBytes(of: uuid.uuid) { Array($0) }
        #expect((bytes[6] >> 4) == 7)

        // Variant should be 10
        #expect((bytes[8] >> 6) == 0b10)
    }
}
