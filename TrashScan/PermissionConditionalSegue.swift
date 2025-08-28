//
//  ReplaceRootViewSegue.swift
//  TrashScan
//
//  Created by Max Maton on 08/07/2025.
//

import UIKit

class PermissionConditionalSegue : UIStoryboardSegue {
    
    override func perform() {
        guard let navController = self.source.navigationController as? ScannerNavigationController else {
            return
        }
        
        if (navController.needsPermissions())
        {
            navController.pushNextPermissionController()
            return
        }
        navController.pushViewController(self.destination, animated: true)
    }
}
