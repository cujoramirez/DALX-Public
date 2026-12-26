//
//  MedicalImage.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import Foundation
import AppKit

struct MedicalImage: Identifiable {

    let id: UUID
    var url: URL
    var name: String
    let image: NSImage?
    let viewLabel: String

    init(
        id: UUID = UUID(),
        url: URL,
        image: NSImage,
        viewLabel: String = "CXR Front view"
    ) {
        self.id = id
        self.url = url
        self.name = url.deletingPathExtension().lastPathComponent
        self.image = image
        self.viewLabel = viewLabel
    }
    // MARK: - Equatable Conformance
    static func == (lhs: MedicalImage, rhs: MedicalImage) -> Bool {
        lhs.id == rhs.id
    }
}
