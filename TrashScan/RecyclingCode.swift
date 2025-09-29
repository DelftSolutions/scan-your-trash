//
//  RecyclingCode.swift
//  TrashScan
//
//  Created by Max Maton on 18/07/2025.
//

import Foundation

struct RecyclingCode
{
    let code: Int
    let label: String
    let description: String
    let recyclability: String
    
    static func create(fromString: String) -> RecyclingCode?
    {
        let intCode = Int(fromString)
        guard let intCode = intCode else {
            return nil
        }
        
        if let code = europeanCodes[intCode] {
            return code
        }
        
        return nil
    }
    
    static let europeanCodes = [
        1: RecyclingCode(code: 1, label: "PET", description: NSLocalizedString("Polyethylene terephthalate", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        2: RecyclingCode(code: 2, label: "PE-HD", description: NSLocalizedString("High-density polyethylene", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        3: RecyclingCode(code: 3, label: "PVC", description: NSLocalizedString("Polyvinyl chloride", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        4: RecyclingCode(code: 4, label: "PE-LD", description: NSLocalizedString("Low-density polyethylene", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        5: RecyclingCode(code: 5, label: "PP", description: NSLocalizedString("Polypropylene", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        6: RecyclingCode(code: 6, label: "PS", description: NSLocalizedString("Polystyrene", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        7: RecyclingCode(code: 7, label: "O", description: NSLocalizedString("All other plastics", comment: ""), recyclability: NSLocalizedString("This is not recyclable", comment: "")),
        8: RecyclingCode(code: 8, label: "", description: NSLocalizedString("Lead–acid battery", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        9: RecyclingCode(code: 9, label: "", description: NSLocalizedString("Alkaline battery", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        10: RecyclingCode(code: 10, label: "NiCD", description: NSLocalizedString("Nickel–cadmium battery", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        11: RecyclingCode(code: 11, label: "NiMH", description: NSLocalizedString("Nickel–metal hydride battery", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        12: RecyclingCode(code: 12, label: "Li", description: NSLocalizedString("Lithium battery", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        13: RecyclingCode(code: 13, label: "SO(Z)", description: NSLocalizedString("Silver-oxide battery", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        14: RecyclingCode(code: 14, label: "CZ", description: NSLocalizedString("Zinc–carbon battery", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        20: RecyclingCode(code: 20, label: "PAP", description: NSLocalizedString("Corrugated fiberboard (cardboard)", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        21: RecyclingCode(code: 21, label: "PAP", description: NSLocalizedString("Non-corrugated fiberboard (paperboard)", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        22: RecyclingCode(code: 22, label: "PAP", description: NSLocalizedString("Paper", comment: ""), recyclability: NSLocalizedString("This material is recyclable", comment: "")),
        40: RecyclingCode(code: 40, label: "FE", description: NSLocalizedString("Steel", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        41: RecyclingCode(code: 41, label: "ALU", description: NSLocalizedString("Aluminum", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        50: RecyclingCode(code: 50, label: "FOR", description: NSLocalizedString("Wood", comment: ""), recyclability: NSLocalizedString("This material is not very recyclable", comment: "")),
        51: RecyclingCode(code: 51, label: "FOR", description: NSLocalizedString("Cork", comment: ""), recyclability: NSLocalizedString("This material is not very recyclable", comment: "")),
        60: RecyclingCode(code: 60, label: "COT", description: NSLocalizedString("Cotton", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        61: RecyclingCode(code: 61, label: "TEX", description: NSLocalizedString("Jute", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        62: RecyclingCode(code: 62, label: "TEX", description: NSLocalizedString("Other textiles", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        63: RecyclingCode(code: 63, label: "TEX", description: NSLocalizedString("Other textiles", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        64: RecyclingCode(code: 64, label: "TEX", description: NSLocalizedString("Other textiles", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        65: RecyclingCode(code: 65, label: "TEX", description: NSLocalizedString("Other textiles", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        66: RecyclingCode(code: 66, label: "TEX", description: NSLocalizedString("Other textiles", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        67: RecyclingCode(code: 67, label: "TEX", description: NSLocalizedString("Other textiles", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        68: RecyclingCode(code: 68, label: "TEX", description: NSLocalizedString("Other textiles", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        69: RecyclingCode(code: 69, label: "TEX", description: NSLocalizedString("Other textiles", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        70: RecyclingCode(code: 70, label: "GL", description: NSLocalizedString("Clear glass", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        71: RecyclingCode(code: 71, label: "GL", description: NSLocalizedString("Green glass", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        72: RecyclingCode(code: 72, label: "GL", description: NSLocalizedString("Brown glass", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        73: RecyclingCode(code: 73, label: "GL", description: NSLocalizedString("Dark sort glass", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        74: RecyclingCode(code: 74, label: "GL", description: NSLocalizedString("Light sort glass", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        75: RecyclingCode(code: 75, label: "GL", description: NSLocalizedString("Light leaded glass", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        76: RecyclingCode(code: 76, label: "GL", description: NSLocalizedString("Leaded glass", comment: ""), recyclability: NSLocalizedString("This material is very recyclable", comment: "")),
        77: RecyclingCode(code: 77, label: "GL", description: NSLocalizedString("Copper mixed glass", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        78: RecyclingCode(code: 78, label: "GL", description: NSLocalizedString("Silver mixed glass", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        79: RecyclingCode(code: 79, label: "GL", description: NSLocalizedString("Gold mixed glass", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        80: RecyclingCode(code: 80, label: "Paper", description: NSLocalizedString("Paper and miscellaneous metals", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        81: RecyclingCode(code: 81, label: "PapPet", description: NSLocalizedString("Paper + Plastic", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        82: RecyclingCode(code: 82, label: "", description: NSLocalizedString("Paper and fibreboard/aluminium", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        83: RecyclingCode(code: 83, label: "", description: NSLocalizedString("Paper and fibreboard/tinplate", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        84: RecyclingCode(code: 84, label: "C/PAP", description: NSLocalizedString("Paper and cardboard/plastic/aluminium", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        85: RecyclingCode(code: 85, label: "", description: NSLocalizedString("Paper and fibreboard/plastic/aluminium", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        87: RecyclingCode(code: 87, label: "CSL", description: NSLocalizedString("Biodegradable plastic", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        90: RecyclingCode(code: 90, label: "", description: NSLocalizedString("Plastics/aluminium", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        91: RecyclingCode(code: 91, label: "", description: NSLocalizedString("Plastics/tinplate", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        92: RecyclingCode(code: 92, label: "", description: NSLocalizedString("Plastics/miscellaneous", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        95: RecyclingCode(code: 95, label: "", description: NSLocalizedString("Glass/plastic", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        96: RecyclingCode(code: 96, label: "", description: NSLocalizedString("Glass/aluminium", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        97: RecyclingCode(code: 97, label: "", description: NSLocalizedString("Glass/tinplate", comment: ""), recyclability: NSLocalizedString("This material is sometimes recyclable", comment: "")),
        98: RecyclingCode(code: 98, label: "", description: NSLocalizedString("Glass/miscellaneous metals", comment: ""), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
        99: RecyclingCode(code: 99, label: "", description: NSLocalizedString("Other", comment: "Material type"), recyclability: NSLocalizedString("This material is not recyclable", comment: "")),
    ]
}
