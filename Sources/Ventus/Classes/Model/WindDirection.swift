//
//  WindDirection.swift
//  Ventus
//
//  Created by fox on 06/06/2023.
//

import Foundation
import VentusGraph

public struct WindDirection {
    let value: Int
    
    var name: String? {
        WindCompass.letters(for: Double(value))
    }
    
    var description : String {
        name ?? "\(value)"
    }
}
