//
//  RecyclingCode.swift
//  TrashScan
//
//  Created by Max Maton on 18/07/2025.
//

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
        1: RecyclingCode(code: 1, label: "PET", description: "Polyethylene terephthalate", recyclability: "This material is recyclable"),
        2: RecyclingCode(code: 2, label: "PE-HD", description: "High-density polyethylene", recyclability: "This material is recyclable"),
        3: RecyclingCode(code: 3, label: "PVC", description: "Polyvinyl chloride", recyclability: "This material is not recyclable"),
        4: RecyclingCode(code: 4, label: "PE-LD", description: "Low-density polyethylene", recyclability: "This material is sometimes recyclable"),
        5: RecyclingCode(code: 5, label: "PP", description: "Polypropylene", recyclability: "This material is recyclable"),
        6: RecyclingCode(code: 6, label: "PS", description: "Polystyrene", recyclability: "This material is not recyclable"),
        7: RecyclingCode(code: 7, label: "O", description: "All other plastics", recyclability: "This is not recyclable"),
        8: RecyclingCode(code: 8, label: "", description: "Lead–acid battery", recyclability: "This material is recyclable"),
        9: RecyclingCode(code: 9, label: "", description: "Alkaline battery", recyclability: "This material is not recyclable"),
        10: RecyclingCode(code: 10, label: "NiCD", description: "Nickel–cadmium battery", recyclability: "This material is recyclable"),
        11: RecyclingCode(code: 11, label: "NiMH", description: "Nickel–metal hydride battery", recyclability: "This material is recyclable"),
        12: RecyclingCode(code: 12, label: "Li", description: "Lithium battery", recyclability: "This material is recyclable"),
        13: RecyclingCode(code: 13, label: "SO(Z)", description: "Silver-oxide battery", recyclability: "This material is recyclable"),
        14: RecyclingCode(code: 14, label: "CZ", description: "Zinc–carbon battery", recyclability: "This material is recyclable"),
        20: RecyclingCode(code: 20, label: "PAP", description: "Corrugated fiberboard (cardboard)", recyclability: "This material is recyclable"),
        21: RecyclingCode(code: 21, label: "PAP", description: "Non-corrugated fiberboard (paperboard)", recyclability: "This material is recyclable"),
        22: RecyclingCode(code: 22, label: "PAP", description: "Paper", recyclability: "This material is recyclable"),
        40: RecyclingCode(code: 40, label: "FE", description: "Steel", recyclability: "This material is very recyclable"),
        41: RecyclingCode(code: 41, label: "ALU", description: "Aluminum", recyclability: "This material is very recyclable"),
        50: RecyclingCode(code: 50, label: "FOR", description: "Wood", recyclability: "This material is not very recyclable"),
        51: RecyclingCode(code: 51, label: "FOR", description: "Cork", recyclability: "This material is not very recyclable"),
        60: RecyclingCode(code: 60, label: "COT", description: "Cotton", recyclability: "This material is sometimes recyclable"),
        61: RecyclingCode(code: 61, label: "TEX", description: "Jute", recyclability: "This material is sometimes recyclable"),
        62: RecyclingCode(code: 62, label: "TEX", description: "Other textiles", recyclability: "This material is not recyclable"),
        63: RecyclingCode(code: 63, label: "TEX", description: "Other textiles", recyclability: "This material is not recyclable"),
        64: RecyclingCode(code: 64, label: "TEX", description: "Other textiles", recyclability: "This material is not recyclable"),
        65: RecyclingCode(code: 65, label: "TEX", description: "Other textiles", recyclability: "This material is not recyclable"),
        66: RecyclingCode(code: 66, label: "TEX", description: "Other textiles", recyclability: "This material is not recyclable"),
        67: RecyclingCode(code: 67, label: "TEX", description: "Other textiles", recyclability: "This material is not recyclable"),
        68: RecyclingCode(code: 68, label: "TEX", description: "Other textiles", recyclability: "This material is not recyclable"),
        69: RecyclingCode(code: 69, label: "TEX", description: "Other textiles", recyclability: "This material is not recyclable"),
        70: RecyclingCode(code: 70, label: "GL", description: "Clear glass", recyclability: "This material is very recyclable"),
        71: RecyclingCode(code: 71, label: "GL", description: "Green glass", recyclability: "This material is very recyclable"),
        72: RecyclingCode(code: 72, label: "GL", description: "Brown glass", recyclability: "This material is very recyclable"),
        73: RecyclingCode(code: 73, label: "GL", description: "Dark sort glass", recyclability: "This material is very recyclable"),
        74: RecyclingCode(code: 74, label: "GL", description: "Light sort glass", recyclability: "This material is very recyclable"),
        75: RecyclingCode(code: 75, label: "GL", description: "Light leaded glass", recyclability: "This material is very recyclable"),
        76: RecyclingCode(code: 76, label: "GL", description: "Leaded glass", recyclability: "This material is very recyclable"),
        77: RecyclingCode(code: 77, label: "GL", description: "Copper mixed glass", recyclability: "This material is sometimes recyclable"),
        78: RecyclingCode(code: 78, label: "GL", description: "Silver mixed glass", recyclability: "This material is sometimes recyclable"),
        79: RecyclingCode(code: 79, label: "GL", description: "Gold mixed glass", recyclability: "This material is sometimes recyclable"),
        80: RecyclingCode(code: 80, label: "Paper", description: "Paper and miscellaneous metals", recyclability: "This material is sometimes recyclable"),
        81: RecyclingCode(code: 81, label: "PapPet", description: "Paper + Plastic", recyclability: "This material is sometimes recyclable"),
        82: RecyclingCode(code: 82, label: "", description: "Paper and fibreboard/aluminium", recyclability: "This material is sometimes recyclable"),
        83: RecyclingCode(code: 83, label: "", description: "Paper and fibreboard/tinplate", recyclability: "This material is sometimes recyclable"),
        84: RecyclingCode(code: 84, label: "C/PAP", description: "Paper and cardboard/plastic/aluminium", recyclability: "This material is sometimes recyclable"),
        85: RecyclingCode(code: 85, label: "", description: "Paper and fibreboard/plastic/aluminium", recyclability: "This material is sometimes recyclable"),
        87: RecyclingCode(code: 87, label: "CSL", description: "Biodegradable plastic", recyclability: "This material is sometimes recyclable"),
        90: RecyclingCode(code: 90, label: "", description: "Plastics/aluminium", recyclability: "This material is sometimes recyclable"),
        91: RecyclingCode(code: 91, label: "", description: "Plastics/tinplate", recyclability: "This material is sometimes recyclable"),
        92: RecyclingCode(code: 92, label: "", description: "Plastics/miscellaneous", recyclability: "This material is not recyclable"),
        95: RecyclingCode(code: 95, label: "", description: "Glass/plastic", recyclability: "This material is not recyclable"),
        96: RecyclingCode(code: 96, label: "", description: "Glass/aluminium", recyclability: "This material is sometimes recyclable"),
        97: RecyclingCode(code: 97, label: "", description: "Glass/tinplate", recyclability: "This material is sometimes recyclable"),
        98: RecyclingCode(code: 98, label: "", description: "Glass/miscellaneous metals", recyclability: "This material is not recyclable"),
        99: RecyclingCode(code: 99, label: "", description: "Other", recyclability: "This material is not recyclable"),
    ]
}
