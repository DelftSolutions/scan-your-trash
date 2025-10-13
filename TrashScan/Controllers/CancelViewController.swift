//
//  CancelViewController.swift
//  TrashScan
//
//  Created by Max Maton on 12/08/2025.
//

import UIKit

class CancelViewController : UIViewController {
    var destinationController: String?
    
    @IBAction func goBack() {
        guard let navController = navigationController else { return }
        
        if let dest = destinationController, let storyboard = storyboard {
            let controller = storyboard.instantiateViewController(withIdentifier: dest)
            navController.pushViewController(controller, animated: true)
        } else {
            navController.popViewController(animated: true)
        }
    }

    @IBAction func cancel() {
        performSegue(withIdentifier: "unwind", sender: self)
        
        guard let navController = navigationController as? ScannerNavigationController else { return }
        
        if let task = navController.analysisTask {
            task.cancel()
        }
    }
}
