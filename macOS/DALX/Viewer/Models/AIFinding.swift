//
//  AIFinding.swift
//  DALX
//
//  Created by Carolyn Santana on 15/08/26.
//

//
//  AIFinding.swift
//  DALX
//

import Foundation

struct AIFinding: Identifiable, Codable {

    let id: UUID
    let abnormality: String
    let confidence: String
    let observation: String

    init(
        id: UUID = UUID(),
        abnormality: String,
        confidence: String = "-",
        observation: String = "No finding detected"
    ) {
        self.id = id
        self.abnormality = abnormality
        self.confidence = confidence
        self.observation = observation
    }
}
