//
//  AppSettingsViewSegue.swift
//  TrashScan
//
//  Created by Max Maton on 08/07/2025.
//

import UIKit

class AppSettingsViewSegue : UIStoryboardSegue {
    
    override func perform() {
        if let appSettings = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(appSettings, options: [:], completionHandler: nil)
        }
    }
}
