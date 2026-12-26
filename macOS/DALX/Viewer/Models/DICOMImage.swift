//
//  DICOMImage.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

//
//  DICOMImage.swift
//  DALX
//

import Foundation

struct DICOMImage {

    // MARK: - Pixel Data

    let pixelData: Data

    // MARK: - Dimensions

    let rows: Int
    let columns: Int

    // MARK: - Pixel Format

    let bitsAllocated: Int
    let bitsStored: Int
    let highBit: Int

    let samplesPerPixel: Int
    let pixelRepresentation: Int

    // MARK: - Photometric Interpretation

    let photometricInterpretation: String

    // MARK: - Display

    let windowCenter: Double?
    let windowWidth: Double?

    // MARK: - Modality Transformation

    let rescaleSlope: Double
    let rescaleIntercept: Double

    // MARK: - Transfer Syntax

    let transferSyntaxUID: String

    // MARK: - Pixel Data Type

    let isEncapsulated: Bool

    // MARK: - Convenience

    var isSigned: Bool {
        pixelRepresentation == 1
    }

    var isMonochrome: Bool {
        photometricInterpretation == "MONOCHROME1"
            || photometricInterpretation == "MONOCHROME2"
    }
}
