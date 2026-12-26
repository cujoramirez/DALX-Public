//
//  Annotation.swift
//  DALX
//
//  Created by Carolyn Santana on 11/08/26.
//

import Foundation
import SwiftUI

struct Annotation: Identifiable {

    let id: UUID

    let title: String
    let score: String

    let rationale: String?
    let verdict: String?
    let isExploratory: Bool
    let detectedClass: String?

    let rect: CGRect

    let color: Color
    let layerName: String

    init(
        id: UUID = UUID(),
        title: String,
        score: String,
        rect: CGRect,
        color: Color,
        layerName: String? = nil,
        rationale: String? = nil,
        verdict: String? = nil,
        isExploratory: Bool = false,
        detectedClass: String? = nil
    ) {
        self.id = id
        self.title = title
        self.score = score
        self.rationale = rationale
        self.verdict = verdict
        self.isExploratory = isExploratory
        self.detectedClass = detectedClass
        self.rect = rect
        self.color = color
        self.layerName = layerName ?? title
    }
}
