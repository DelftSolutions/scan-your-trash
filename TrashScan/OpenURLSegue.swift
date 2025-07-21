//
//  OpenURLSegue.swift
//  TrashScan
//
//  Created by Max Maton on 08/07/2025.
//

import UIKit

// Reusing the identifier this way is a bit hacky but it makes it easy to design the onboarding
class OpenURLSegue: UIStoryboardSegue {
    
    override func perform() {
        UIApplication.shared.open(Foundation.URL(string: identifier!)!)
    }
}
