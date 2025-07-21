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
        //...
    ]
}
