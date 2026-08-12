//
//  ROIRectangle.swift
//  DALX
//
//  Created by Teo Apriyandi on 12/08/26.
//
import Foundation
import CoreGraphics

struct ROIRectangle: Identifiable {
    let id = UUID()
    var start: CGPoint
    var end: CGPoint
    
    // Automatically calculates the correct origin and size regardless of which direction the user drags
    var rect: CGRect {
        CGRect(
            x: min(start.x, end.x),
            y: min(start.y, end.y),
            width: abs(end.x - start.x),
            height: abs(end.y - start.y)
        )
    }
    
    // Calculates the area in pixels
    var area: Double {
        Double(rect.width * rect.height)
    }
}
