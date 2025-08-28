//
//  SkippableViewController.swift
//  TrashScan
//
//  Created by Max Maton on 11/08/2025.
//

import UIKit

class SkippableViewController: UIViewController {
    
    @IBAction func performSkip(sender: Any?) {
        if UserDefaults.standard.bool(forKey: "skip_explainer") {
            self.performSegue(withIdentifier: "skip", sender: sender)
        } else {
            self.performSegue(withIdentifier: "no_skip", sender: sender)
        }
    }
    
    @IBAction func skipToScanner() {
        guard let storyboard = storyboard else {
            return
        }
        guard let navController = navigationController else {
            return
        }
            
        let view = storyboard.instantiateViewController(identifier: "scanner")
        navController.pushViewController(view, animated: true)
    }
}
