//
//  DICOMParser.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

//
//  DICOMParser.swift
//  DALX
//

import Foundation

final class DICOMParser {

    // MARK: - Properties

    private let data: Data

    private var offset: Int = 0

    private var littleEndian: Bool = true

    private var explicitVR: Bool = true

    private var transferSyntaxUID =
        "1.2.840.10008.1.2"

    // MARK: - Parsed Values

    private var rows: Int?

    private var columns: Int?

    private var bitsAllocated: Int?

    private var bitsStored: Int?

    private var highBit: Int?

    private var samplesPerPixel: Int?

    private var pixelRepresentation: Int?

    private var photometricInterpretation: String?

    private var windowCenter: Double?

    private var windowWidth: Double?

    private var rescaleSlope: Double = 1.0

    private var rescaleIntercept: Double = 0.0

    private var pixelData: Data?

    // MARK: - Init

    init(data: Data) {
        self.data = data
    }

    // MARK: - Public Parse

    func parse() throws -> DICOMImage {

        try validateFile()

        try readFileMetaInformation()

        try configureTransferSyntax()

        try readDataset()

        guard let rows else {
            throw DICOMParserError.missingTag(
                "Rows (0028,0010)"
            )
        }

        guard let columns else {
            throw DICOMParserError.missingTag(
                "Columns (0028,0011)"
            )
        }

        guard let bitsAllocated else {
            throw DICOMParserError.missingTag(
                "Bits Allocated (0028,0100)"
            )
        }

        guard let bitsStored else {
            throw DICOMParserError.missingTag(
                "Bits Stored (0028,0101)"
            )
        }

        guard let highBit else {
            throw DICOMParserError.missingTag(
                "High Bit (0028,0102)"
            )
        }

        guard let samplesPerPixel else {
            throw DICOMParserError.missingTag(
                "Samples per Pixel (0028,0002)"
            )
        }

        guard let pixelRepresentation else {
            throw DICOMParserError.missingTag(
                "Pixel Representation (0028,0103)"
            )
        }

        guard let photometricInterpretation else {
            throw DICOMParserError.missingTag(
                "Photometric Interpretation (0028,0004)"
            )
        }

        guard let pixelData else {
            throw DICOMParserError.missingTag(
                "Pixel Data (7FE0,0010)"
            )
        }

        return DICOMImage(
            pixelData: pixelData,

            rows: rows,
            columns: columns,

            bitsAllocated: bitsAllocated,
            bitsStored: bitsStored,
            highBit: highBit,

            samplesPerPixel: samplesPerPixel,
            pixelRepresentation: pixelRepresentation,

            photometricInterpretation:
                photometricInterpretation,

            windowCenter: windowCenter,
            windowWidth: windowWidth,

            rescaleSlope: rescaleSlope,
            rescaleIntercept: rescaleIntercept,

            transferSyntaxUID:
                transferSyntaxUID,

            isEncapsulated:
                isEncapsulatedTransferSyntax(
                    transferSyntaxUID
                )
        )
    }
}

// MARK: - File Validation

private extension DICOMParser {

    func validateFile() throws {

        guard data.count >= 8 else {
            throw DICOMParserError.invalidFile
        }

        // Standard DICOM Part 10 file.
        //
        // 128-byte preamble + "DICM"
        if data.count >= 132 {

            let magic = data.subdata(
                in: 128..<132
            )

            let magicString = String(
                data: magic,
                encoding: .ascii
            )

            if magicString == "DICM" {

                offset = 132

                return
            }
        }

        // Dataset without Part 10 header.
        offset = 0
    }
}

// MARK: - File Meta Information

private extension DICOMParser {

    func readFileMetaInformation() throws {

        // No Part 10 header.
        //
        // Default to Implicit VR Little Endian.
        guard offset == 132 else {

            transferSyntaxUID =
                "1.2.840.10008.1.2"

            return
        }

        // File Meta Information is always:
        //
        // Group 0002
        // Explicit VR
        // Little Endian
        //
        while offset + 8 <= data.count {

            let group =
                try readUInt16()

            let element =
                try readUInt16()

            // First non-0002 tag means
            // File Meta Information is finished.
            if group != 0x0002 {

                offset -= 4

                return
            }

            let vr =
                try readASCII(
                    count: 2
                )

            let length: Int

            if usesLongLengthVR(vr) {

                _ = try readUInt16()

                length =
                    try readUInt32()

            } else {

                length =
                Int(try readUInt16())
            }

            let value =
                try readBytes(
                    count: length
                )

            // (0002,0010)
            // Transfer Syntax UID
            if group == 0x0002
                && element == 0x0010 {

                transferSyntaxUID =
                    decodeString(value)
            }
        }
    }
}

// MARK: - Transfer Syntax

private extension DICOMParser {

    func configureTransferSyntax() throws {

        switch transferSyntaxUID {

        // Implicit VR Little Endian
        case "1.2.840.10008.1.2":

            littleEndian = true
            explicitVR = false

        // Explicit VR Little Endian
        case "1.2.840.10008.1.2.1":

            littleEndian = true
            explicitVR = true

        // Explicit VR Big Endian
        case "1.2.840.10008.1.2.2":

            littleEndian = false
            explicitVR = true

        // JPEG Baseline 8-bit
        case "1.2.840.10008.1.2.4.50":

            littleEndian = true
            explicitVR = true

        // JPEG 2000 Image Compression (Lossless Only)
        case "1.2.840.10008.1.2.4.90":

            littleEndian = true
            explicitVR = true

        // JPEG 2000 Image Compression
        case "1.2.840.10008.1.2.4.91":

            littleEndian = true
            explicitVR = true

        default:

            throw DICOMParserError
                .unsupportedTransferSyntax(
                    transferSyntaxUID
                )
        }
    }
}

// MARK: - Dataset

private extension DICOMParser {

    func readDataset() throws {

        while offset + 8 <= data.count {

            let group =
                try readUInt16()

            let element =
                try readUInt16()

            // Item / Sequence related tags.
            if group == 0xFFFE {

                try skipItem(
                    element: element
                )

                continue
            }

            let tag =
                DICOMTag(
                    group: group,
                    element: element
                )

            let vr: String

            let length: Int

            if explicitVR {

                vr =
                    try readASCII(
                        count: 2
                    )

                if usesLongLengthVR(vr) {

                    // Reserved bytes.
                    _ = try readUInt16()

                    length =
                        try readUInt32()

                } else {

                    length =
                    Int(try readUInt16())
                }

            } else {

                vr = ""

                length =
                    try readUInt32()
            }

            // MARK: Encapsulated Pixel Data

            if tag == .pixelData
                && length == Int(UInt32.max) {

                pixelData =
                    try readEncapsulatedPixelData()

                return
            }

            // MARK: Undefined Length

            if length == Int(UInt32.max) {

                try skipUndefinedLength()

                continue
            }

            let value =
                try readBytes(
                    count: length
                )

            try process(
                tag: tag,
                vr: vr,
                value: value
            )

            if pixelData != nil {

                return
            }
        }
    }
}

// MARK: - Process Tags

private extension DICOMParser {

    func process(
        tag: DICOMTag,
        vr: String,
        value: Data
    ) throws {

        switch tag {

        // (0028,0002)
        // Samples per Pixel
        case .samplesPerPixel:

            samplesPerPixel =
                try decodeUInt16(value)

        // (0028,0004)
        // Photometric Interpretation
        case .photometricInterpretation:

            photometricInterpretation =
                decodeString(value)

        // (0028,0010)
        // Rows
        case .rows:

            rows =
                try decodeUInt16(value)

        // (0028,0011)
        // Columns
        case .columns:

            columns =
                try decodeUInt16(value)

        // (0028,0100)
        // Bits Allocated
        case .bitsAllocated:

            bitsAllocated =
                try decodeUInt16(value)

        // (0028,0101)
        // Bits Stored
        case .bitsStored:

            bitsStored =
                try decodeUInt16(value)

        // (0028,0102)
        // High Bit
        case .highBit:

            highBit =
                try decodeUInt16(value)

        // (0028,0103)
        // Pixel Representation
        case .pixelRepresentation:

            pixelRepresentation =
                try decodeUInt16(value)

        // (0028,1050)
        // Window Center
        case .windowCenter:

            windowCenter =
                decodeDouble(value)

        // (0028,1051)
        // Window Width
        case .windowWidth:

            windowWidth =
                decodeDouble(value)

        // (0028,1052)
        // Rescale Intercept
        case .rescaleIntercept:

            rescaleIntercept =
                decodeDouble(value)
                ?? 0.0

        // (0028,1053)
        // Rescale Slope
        case .rescaleSlope:

            rescaleSlope =
                decodeDouble(value)
                ?? 1.0

        // (7FE0,0010)
        // Pixel Data
        case .pixelData:

            pixelData = value

        default:

            break
        }
    }
}

// MARK: - Encapsulated Pixel Data

private extension DICOMParser {

    func readEncapsulatedPixelData() throws -> Data {

        var jpegData = Data()

        var isFirstItem = true

        while offset + 8 <= data.count {

            let group =
                try readUInt16()

            let element =
                try readUInt16()

            let length =
                try readUInt32()

            // Sequence Delimitation Item
            //
            // FFFE,E0DD
            if group == 0xFFFE
                && element == 0xE0DD {

                return jpegData
            }

            // Encapsulated Pixel Data
            // must contain Item tags.
            //
            // FFFE,E000
            guard group == 0xFFFE
                    && element == 0xE000
            else {

                throw DICOMParserError
                    .invalidEncapsulatedPixelData
            }

            guard length != Int(UInt32.max) else {

                throw DICOMParserError
                    .invalidEncapsulatedPixelData
            }

            let fragment =
                try readBytes(
                    count: length
                )

            // First item is Basic Offset Table.
            //
            // We do not need it for the
            // single-frame JPEG test case.
            if isFirstItem {

                isFirstItem = false

                continue
            }

            // Actual JPEG fragment.
            jpegData.append(
                fragment
            )
        }

        throw DICOMParserError
            .unexpectedEnd
    }
}

// MARK: - Reading

private extension DICOMParser {

    func readUInt16() throws -> UInt16 {

        guard offset + 2 <= data.count else {

            throw DICOMParserError
                .unexpectedEnd
        }

        let first =
            UInt16(data[offset])

        let second =
            UInt16(data[offset + 1])

        offset += 2

        if littleEndian {

            return first
                | (second << 8)

        } else {

            return (first << 8)
                | second
        }
    }

    func readUInt32() throws -> Int {

        guard offset + 4 <= data.count else {

            throw DICOMParserError
                .unexpectedEnd
        }

        let b0 =
            UInt32(data[offset])

        let b1 =
            UInt32(data[offset + 1])

        let b2 =
            UInt32(data[offset + 2])

        let b3 =
            UInt32(data[offset + 3])

        offset += 4

        let value: UInt32

        if littleEndian {

            value =
                b0
                | (b1 << 8)
                | (b2 << 16)
                | (b3 << 24)

        } else {

            value =
                (b0 << 24)
                | (b1 << 16)
                | (b2 << 8)
                | b3
        }

        return Int(value)
    }

    func readBytes(
        count: Int
    ) throws -> Data {

        guard count >= 0 else {

            throw DICOMParserError
                .invalidLength
        }

        guard offset + count <= data.count else {

            throw DICOMParserError
                .unexpectedEnd
        }

        let result =
            data[
                offset..<(offset + count)
            ]

        offset += count

        return Data(result)
    }

    func readASCII(
        count: Int
    ) throws -> String {

        let bytes =
            try readBytes(
                count: count
            )

        guard let string =
                String(
                    data: bytes,
                    encoding: .ascii
                )
        else {

            throw DICOMParserError
                .invalidString
        }

        return string
    }
}

// MARK: - Decode Values

private extension DICOMParser {

    func decodeUInt16(
        _ value: Data
    ) throws -> Int {

        guard value.count >= 2 else {

            throw DICOMParserError
                .invalidValue
        }

        let first =
            UInt16(value[value.startIndex])

        let second =
            UInt16(
                value[value.startIndex + 1]
            )

        let result: UInt16

        if littleEndian {

            result =
                first
                | (second << 8)

        } else {

            result =
                (first << 8)
                | second
        }

        return Int(result)
    }

    func decodeString(
        _ value: Data
    ) -> String {

        let string =
            String(
                data: value,
                encoding: .ascii
            ) ?? ""

        return string
            .replacingOccurrences(
                of: "\0",
                with: ""
            )
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )
    }

    func decodeDouble(
        _ value: Data
    ) -> Double? {

        let string =
            decodeString(value)

        let firstValue =
            string
                .split(separator: "\\")
                .first
                .map(String.init)

        guard let firstValue else {
            return nil
        }

        return Double(
            firstValue.trimmingCharacters(
                in: .whitespaces
            )
        )
    }
}

// MARK: - VR

private extension DICOMParser {

    func usesLongLengthVR(
        _ vr: String
    ) -> Bool {

        switch vr {

        case "OB",
             "OD",
             "OF",
             "OL",
             "OV",
             "OW",
             "SQ",
             "UC",
             "UR",
             "UT",
             "UN":

            return true

        default:

            return false
        }
    }
}

// MARK: - Sequence Handling

private extension DICOMParser {

    func skipItem(
        element: UInt16
    ) throws {

        // Item
        // FFFE,E000
        if element == 0xE000 {

            let length =
                try readUInt32()

            if length == Int(UInt32.max) {

                try skipUndefinedItem()

            } else {

                offset += length

                guard offset <= data.count else {

                    throw DICOMParserError
                        .unexpectedEnd
                }
            }

            return
        }

        // Item Delimitation
        // FFFE,E00D
        if element == 0xE00D {

            _ = try readUInt32()

            return
        }

        // Sequence Delimitation
        // FFFE,E0DD
        if element == 0xE0DD {

            _ = try readUInt32()

            return
        }

        throw DICOMParserError
            .unexpectedSequenceTag
    }

    func skipUndefinedLength() throws {

        while offset + 8 <= data.count {

            let group =
                try readUInt16()

            let element =
                try readUInt16()

            let length =
                try readUInt32()

            // Sequence Delimitation
            if group == 0xFFFE
                && element == 0xE0DD {

                return
            }

            // Item
            if group == 0xFFFE
                && element == 0xE000 {

                if length == Int(UInt32.max) {

                    try skipUndefinedItem()

                } else {

                    offset += length

                    guard offset <= data.count else {

                        throw DICOMParserError
                            .unexpectedEnd
                    }
                }

            } else {

                if length == Int(UInt32.max) {

                    try skipUndefinedLength()

                } else {

                    offset += length

                    guard offset <= data.count else {

                        throw DICOMParserError
                            .unexpectedEnd
                    }
                }
            }
        }

        throw DICOMParserError
            .unexpectedEnd
    }

    func skipUndefinedItem() throws {

        while offset + 8 <= data.count {

            let group =
                try readUInt16()

            let element =
                try readUInt16()

            let length =
                try readUInt32()

            // Item Delimitation
            if group == 0xFFFE
                && element == 0xE00D {

                return
            }

            if length == Int(UInt32.max) {

                try skipUndefinedItem()

            } else {

                offset += length

                guard offset <= data.count else {

                    throw DICOMParserError
                        .unexpectedEnd
                }
            }
        }

        throw DICOMParserError
            .unexpectedEnd
    }
}

// MARK: - Transfer Syntax Helpers

private extension DICOMParser {

    func isEncapsulatedTransferSyntax(
        _ uid: String
    ) -> Bool {

        switch uid {

        // JPEG Baseline 8-bit
        case "1.2.840.10008.1.2.4.50",
             // JPEG 2000 Image Compression (Lossless Only)
             "1.2.840.10008.1.2.4.90",
             // JPEG 2000 Image Compression
             "1.2.840.10008.1.2.4.91":

            return true

        default:

            return false
        }
    }
}

// MARK: - DICOM Tag

private struct DICOMTag: Equatable {

    let group: UInt16
    let element: UInt16

    // MARK: Image Pixel Module

    static let samplesPerPixel =
        DICOMTag(
            group: 0x0028,
            element: 0x0002
        )

    static let photometricInterpretation =
        DICOMTag(
            group: 0x0028,
            element: 0x0004
        )

    static let rows =
        DICOMTag(
            group: 0x0028,
            element: 0x0010
        )

    static let columns =
        DICOMTag(
            group: 0x0028,
            element: 0x0011
        )

    static let bitsAllocated =
        DICOMTag(
            group: 0x0028,
            element: 0x0100
        )

    static let bitsStored =
        DICOMTag(
            group: 0x0028,
            element: 0x0101
        )

    static let highBit =
        DICOMTag(
            group: 0x0028,
            element: 0x0102
        )

    static let pixelRepresentation =
        DICOMTag(
            group: 0x0028,
            element: 0x0103
        )

    // MARK: Display

    static let windowCenter =
        DICOMTag(
            group: 0x0028,
            element: 0x1050
        )

    static let windowWidth =
        DICOMTag(
            group: 0x0028,
            element: 0x1051
        )

    // MARK: Modality

    static let rescaleIntercept =
        DICOMTag(
            group: 0x0028,
            element: 0x1052
        )

    static let rescaleSlope =
        DICOMTag(
            group: 0x0028,
            element: 0x1053
        )

    // MARK: Pixel Data

    static let pixelData =
        DICOMTag(
            group: 0x7FE0,
            element: 0x0010
        )
}

// MARK: - Errors

enum DICOMParserError:
    LocalizedError {

    case invalidFile

    case unexpectedEnd

    case invalidLength

    case invalidString

    case invalidValue

    case missingTag(String)

    case unsupportedTransferSyntax(String)

    case invalidEncapsulatedPixelData

    case unexpectedSequenceTag

    var errorDescription: String? {

        switch self {

        case .invalidFile:

            return """
            Invalid DICOM file.
            """

        case .unexpectedEnd:

            return """
            Unexpected end of DICOM file.
            """

        case .invalidLength:

            return """
            Invalid DICOM value length.
            """

        case .invalidString:

            return """
            Invalid DICOM string value.
            """

        case .invalidValue:

            return """
            Invalid DICOM value.
            """

        case .missingTag(let tag):

            return """
            Missing DICOM tag: \(tag)
            """

        case .unsupportedTransferSyntax(let uid):

            return """
            Unsupported DICOM Transfer Syntax: \(uid)
            """

        case .invalidEncapsulatedPixelData:

            return """
            Invalid encapsulated DICOM Pixel Data.
            """

        case .unexpectedSequenceTag:

            return """
            Unexpected DICOM sequence tag.
            """
        }
    }
}
