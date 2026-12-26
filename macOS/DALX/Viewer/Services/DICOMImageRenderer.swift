//
//  DICOMImageRenderer.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

//
//  DICOMImageRenderer.swift
//  DALX
//

import Foundation
import AppKit
import CoreGraphics
import ImageIO

final class DICOMImageRenderer {

    // MARK: - Public

    func render(
        _ dicom: DICOMImage
    ) throws -> NSImage {

        // MARK: Encapsulated (JPEG Baseline, JPEG 2000, ...)
        //
        // CGImageSourceCreateWithData auto-detects the actual codec from the
        // byte stream itself -- this path was never JPEG-specific, it just
        // hadn't been offered anything else. DICOM's encapsulated pixel-data
        // container format (Basic Offset Table + fragment sequence) is the
        // same regardless of which codec is inside it, so isEncapsulated is
        // the right dispatch condition, not a per-codec flag.

        if dicom.isEncapsulated {

            return try renderEncapsulated(
                dicom
            )
        }

        // MARK: Native Grayscale

        guard dicom.samplesPerPixel == 1 else {

            throw DICOMRendererError
                .unsupportedSamplesPerPixel(
                    dicom.samplesPerPixel
                )
        }

        guard dicom.isMonochrome else {

            throw DICOMRendererError
                .unsupportedPhotometricInterpretation(
                    dicom.photometricInterpretation
                )
        }

        guard dicom.rows > 0,
              dicom.columns > 0 else {

            throw DICOMRendererError
                .invalidDimensions
        }

        switch dicom.bitsAllocated {

        case 8:

            return try render8Bit(
                dicom
            )

        case 16:

            return try render16Bit(
                dicom
            )

        default:

            throw DICOMRendererError
                .unsupportedBitDepth(
                    dicom.bitsAllocated
                )
        }
    }
}

// MARK: - Encapsulated (ImageIO-decodable codecs)

private extension DICOMImageRenderer {

    func renderEncapsulated(
        _ dicom: DICOMImage
    ) throws -> NSImage {

        let data =
            dicom.pixelData

        guard !data.isEmpty else {

            throw DICOMRendererError
                .invalidPixelData
        }

        guard let source =
                CGImageSourceCreateWithData(
                    data as CFData,
                    nil
                )
        else {

            throw DICOMRendererError
                .failedToCreateImageSource
        }

        guard let decodedImage =
                CGImageSourceCreateImageAtIndex(
                    source,
                    0,
                    nil
                )
        else {

            throw DICOMRendererError
                .failedToDecodeJPEG
        }

        // ImageIO's raw decode does not use anywhere near its full 0-255
        // range on real files -- confirmed on one JPEG 2000 study: min=0,
        // max=16 out of 255, because the original higher bit depth was
        // truncated on the way down, not rescaled. A DICOM viewer is
        // expected to window/normalize regardless of codec; ImageIO has no
        // notion of that. MONOCHROME1's inversion (0 = white, max = black,
        // the opposite of ordinary grayscale -- render8Bit/render16Bit below
        // already handle it for non-encapsulated pixel data) is folded into
        // the same pass. Without the stretch, inverting a near-black image
        // just produces a near-white one -- both unreadable.
        let cgImage =
            normalizeEncapsulated(
                decodedImage,
                invert: dicom.photometricInterpretation == "MONOCHROME1"
            ) ?? decodedImage

        return NSImage(
            cgImage: cgImage,
            size: NSSize(
                width: cgImage.width,
                height: cgImage.height
            )
        )
    }

    /// Re-renders `image` to 8-bit grayscale, finds its actual min/max, and
    /// linearly stretches (optionally also inverting) so the result uses the
    /// full 0-255 range. Returns nil (falls back to the un-stretched image)
    /// only if CGContext setup fails; a genuinely flat image (min == max)
    /// returns the image unchanged rather than dividing by zero.
    func normalizeEncapsulated(
        _ image: CGImage,
        invert: Bool
    ) -> CGImage? {

        let width = image.width
        let height = image.height

        guard width > 0, height > 0 else {
            return nil
        }

        var buffer = [UInt8](repeating: 0, count: width * height)
        let graySpace = CGColorSpaceCreateDeviceGray()
        var result: CGImage?

        buffer.withUnsafeMutableBytes { rawBuffer in

            guard let baseAddress = rawBuffer.baseAddress,
                  let context = CGContext(
                    data: baseAddress,
                    width: width,
                    height: height,
                    bitsPerComponent: 8,
                    bytesPerRow: width,
                    space: graySpace,
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                  )
            else {
                return
            }

            context.draw(
                image,
                in: CGRect(x: 0, y: 0, width: width, height: height)
            )

            let pixels = rawBuffer.bindMemory(to: UInt8.self)

            var minValue: UInt8 = 255
            var maxValue: UInt8 = 0
            for value in pixels {
                if value < minValue { minValue = value }
                if value > maxValue { maxValue = value }
            }

            guard maxValue > minValue else {
                result = image
                return
            }

            let range = Double(maxValue - minValue)
            for i in 0..<pixels.count {
                let stretched = (Double(pixels[i]) - Double(minValue)) / range * 255.0
                let finalValue = invert ? (255.0 - stretched) : stretched
                pixels[i] = UInt8(clamping: Int(finalValue.rounded()))
            }

            result = context.makeImage()
        }

        return result
    }
}

// MARK: - 8 Bit

private extension DICOMImageRenderer {

    func render8Bit(
        _ dicom: DICOMImage
    ) throws -> NSImage {

        let pixelCount =
            dicom.rows
            * dicom.columns

        let bytes =
            [UInt8](
                dicom.pixelData
            )

        guard bytes.count >= pixelCount else {

            throw DICOMRendererError
                .invalidPixelData
        }

        let window =
            calculateWindowFor8Bit(
                dicom: dicom,
                bytes: bytes,
                pixelCount: pixelCount
            )

        var output =
            [UInt8](
                repeating: 0,
                count: pixelCount
            )

        for index in 0..<pixelCount {

            let rawValue =
                Double(
                    bytes[index]
                )

            let modalityValue =
                rawValue
                * dicom.rescaleSlope
                + dicom.rescaleIntercept

            output[index] =
                mapToGrayscale(
                    value: modalityValue,
                    center: window.center,
                    width: window.width,
                    invert:
                        dicom.photometricInterpretation
                        == "MONOCHROME1"
                )
        }

        return try makeNSImage(
            pixels: output,
            width: dicom.columns,
            height: dicom.rows
        )
    }
}

// MARK: - 16 Bit

private extension DICOMImageRenderer {

    func render16Bit(
        _ dicom: DICOMImage
    ) throws -> NSImage {

        let pixelCount =
            dicom.rows
            * dicom.columns

        let requiredBytes =
            pixelCount * 2

        let bytes =
            [UInt8](
                dicom.pixelData
            )

        guard bytes.count >= requiredBytes else {

            throw DICOMRendererError
                .invalidPixelData
        }

        var modalityPixels =
            [Double](
                repeating: 0,
                count: pixelCount
            )

        for index in 0..<pixelCount {

            let byteIndex =
                index * 2

            let first =
                UInt16(
                    bytes[byteIndex]
                )

            let second =
                UInt16(
                    bytes[byteIndex + 1]
                )

            let rawValue: UInt16

            if dicom.transferSyntaxUID
                == "1.2.840.10008.1.2.2" {

                // Explicit VR Big Endian
                rawValue =
                    (first << 8)
                    | second

            } else {

                // Little Endian
                rawValue =
                    first
                    | (second << 8)
            }

            let pixelValue =
                decodePixelValue(
                    rawValue,
                    bitsStored:
                        dicom.bitsStored,
                    pixelRepresentation:
                        dicom.pixelRepresentation
                )

            modalityPixels[index] =
                Double(pixelValue)
                * dicom.rescaleSlope
                + dicom.rescaleIntercept
        }

        let window =
            calculateWindowFor16Bit(
                dicom: dicom,
                pixels: modalityPixels
            )

        var output =
            [UInt8](
                repeating: 0,
                count: pixelCount
            )

        for index in 0..<pixelCount {

            output[index] =
                mapToGrayscale(
                    value:
                        modalityPixels[index],
                    center:
                        window.center,
                    width:
                        window.width,
                    invert:
                        dicom.photometricInterpretation
                        == "MONOCHROME1"
                )
        }

        return try makeNSImage(
            pixels: output,
            width: dicom.columns,
            height: dicom.rows
        )
    }
}

// MARK: - Pixel Decode

private extension DICOMImageRenderer {

    func decodePixelValue(
        _ raw: UInt16,
        bitsStored: Int,
        pixelRepresentation: Int
    ) -> Int {

        guard bitsStored > 0 else {
            return 0
        }

        // Unsigned
        if pixelRepresentation == 0 {

            if bitsStored >= 16 {
                return Int(raw)
            }

            let mask =
                UInt16(
                    (1 << bitsStored) - 1
                )

            return Int(
                raw & mask
            )
        }

        // Signed 16-bit
        if bitsStored >= 16 {

            return Int(
                Int16(
                    bitPattern: raw
                )
            )
        }

        let mask =
            UInt16(
                (1 << bitsStored) - 1
            )

        let value =
            raw & mask

        let signBit =
            UInt16(
                1 << (bitsStored - 1)
            )

        if value & signBit != 0 {

            return Int(value)
                - (1 << bitsStored)
        }

        return Int(value)
    }
}

// MARK: - Windowing

private extension DICOMImageRenderer {

    struct Window {

        let center: Double

        let width: Double
    }

    func calculateWindowFor8Bit(
        dicom: DICOMImage,
        bytes: [UInt8],
        pixelCount: Int
    ) -> Window {

        // Use DICOM Window Center / Width
        // when available.

        if let center =
            dicom.windowCenter,
           let width =
            dicom.windowWidth,
           width > 0 {

            return Window(
                center: center,
                width: width
            )
        }

        // Otherwise calculate automatically.

        var minimum =
            Double.greatestFiniteMagnitude

        var maximum =
            -Double.greatestFiniteMagnitude

        for index in 0..<pixelCount {

            let value =
                Double(
                    bytes[index]
                )
                * dicom.rescaleSlope
                + dicom.rescaleIntercept

            minimum =
                min(
                    minimum,
                    value
                )

            maximum =
                max(
                    maximum,
                    value
                )
        }

        return automaticWindow(
            minimum: minimum,
            maximum: maximum
        )
    }

    func calculateWindowFor16Bit(
        dicom: DICOMImage,
        pixels: [Double]
    ) -> Window {

        if let center =
            dicom.windowCenter,
           let width =
            dicom.windowWidth,
           width > 0 {

            return Window(
                center: center,
                width: width
            )
        }

        guard let minimum =
                pixels.min(),
              let maximum =
                pixels.max()
        else {

            return Window(
                center: 127.5,
                width: 255
            )
        }

        return automaticWindow(
            minimum: minimum,
            maximum: maximum
        )
    }

    func automaticWindow(
        minimum: Double,
        maximum: Double
    ) -> Window {

        guard maximum > minimum else {

            return Window(
                center: minimum,
                width: 1
            )
        }

        return Window(
            center:
                (minimum + maximum) / 2,

            width:
                maximum - minimum
        )
    }

    func mapToGrayscale(
        value: Double,
        center: Double,
        width: Double,
        invert: Bool
    ) -> UInt8 {

        guard width > 1 else {

            return invert
                ? 255
                : 0
        }

        let lower =
            center
            - 0.5
            - (width - 1) / 2

        let upper =
            center
            - 0.5
            + (width - 1) / 2

        let normalized: Double

        if value <= lower {

            normalized = 0

        } else if value > upper {

            normalized = 1

        } else {

            normalized =
                (
                    (
                        value
                        - (center - 0.5)
                    )
                    / (width - 1)
                )
                + 0.5
        }

        let clamped =
            max(
                0,
                min(
                    1,
                    normalized
                )
            )

        let grayscale =
            UInt8(
                (clamped * 255)
                    .rounded()
            )

        if invert {

            return 255 - grayscale

        } else {

            return grayscale
        }
    }
}

// MARK: - NSImage

private extension DICOMImageRenderer {

    func makeNSImage(
        pixels: [UInt8],
        width: Int,
        height: Int
    ) throws -> NSImage {

        guard pixels.count ==
                width * height else {

            throw DICOMRendererError
                .invalidOutputPixelCount
        }

        let pixelData =
            Data(pixels)

        guard let provider =
                CGDataProvider(
                    data:
                        pixelData as CFData
                )
        else {

            throw DICOMRendererError
                .failedToCreateDataProvider
        }

        let colorSpace =
            CGColorSpaceCreateDeviceGray()

        let bitmapInfo =
            CGBitmapInfo(
                rawValue:
                    CGImageAlphaInfo
                        .none
                        .rawValue
            )

        guard let cgImage =
                CGImage(
                    width: width,
                    height: height,

                    bitsPerComponent: 8,
                    bitsPerPixel: 8,

                    bytesPerRow: width,

                    space: colorSpace,

                    bitmapInfo: bitmapInfo,

                    provider: provider,

                    decode: nil,

                    shouldInterpolate: false,

                    intent:
                        .defaultIntent
                )
        else {

            throw DICOMRendererError
                .failedToCreateCGImage
        }

        return NSImage(
            cgImage: cgImage,
            size: NSSize(
                width: width,
                height: height
            )
        )
    }
}

// MARK: - Errors

enum DICOMRendererError:
    LocalizedError {

    case unsupportedSamplesPerPixel(
        Int
    )

    case unsupportedPhotometricInterpretation(
        String
    )

    case unsupportedBitDepth(
        Int
    )

    case invalidDimensions

    case invalidPixelData

    case invalidOutputPixelCount

    case failedToCreateDataProvider

    case failedToCreateCGImage

    case failedToCreateImageSource

    case failedToDecodeJPEG

    var errorDescription: String? {

        switch self {

        case .unsupportedSamplesPerPixel(
            let count
        ):

            return """
            Unsupported Samples Per Pixel: \(count).
            Only grayscale images are supported.
            """

        case .unsupportedPhotometricInterpretation(
            let interpretation
        ):

            return """
            Unsupported Photometric Interpretation:
            \(interpretation)
            """

        case .unsupportedBitDepth(
            let bits
        ):

            return """
            Unsupported Bits Allocated: \(bits).
            Only 8-bit and 16-bit images are supported.
            """

        case .invalidDimensions:

            return """
            Invalid DICOM image dimensions.
            """

        case .invalidPixelData:

            return """
            DICOM Pixel Data is incomplete or invalid.
            """

        case .invalidOutputPixelCount:

            return """
            Invalid output pixel buffer.
            """

        case .failedToCreateDataProvider:

            return """
            Failed to create CGDataProvider.
            """

        case .failedToCreateCGImage:

            return """
            Failed to create CGImage.
            """

        case .failedToCreateImageSource:

            return """
            Failed to create JPEG image source.
            """

        case .failedToDecodeJPEG:

            return """
            Failed to decode JPEG Pixel Data.
            """
        }
    }
}
