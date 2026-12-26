//
//  MeassurementLine.swift
//  DALX
//
//  Created by Teo Apriyandi on 11/08/26.
//
import Foundation

struct MeasurementLine: Identifiable {
    let id = UUID()
    var start: CGPoint
    var end: CGPoint

    // Calculates the Euclidean distance in pixels
    var distance: Double {
        Double(hypot(end.x - start.x, end.y - start.y))
    }
}
