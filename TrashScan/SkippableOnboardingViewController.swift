//
//  SkippableViewController.swift
//  TrashScan
//
//  Created by Max Maton on 11/08/2025.
//

import UIKit
import AVKit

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
        
        let alert = UIAlertController(title: NSLocalizedString("Are you sure you want to skip the instructions?", comment: ""), message: NSLocalizedString("You can always review the instructions by pressing ‘?’ while scanning", comment: ""), preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: NSLocalizedString("Skip once", comment: "Skip instructions"), style: .default, handler: { _ in
            UserDefaults.standard.set(false, forKey: "skip_explainer")

            let view = storyboard.instantiateViewController(identifier: "scanner")
            navController.pushViewController(view, animated: true)
        }))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Always skip instructions", comment: ""), style: .default, handler: { _ in
            UserDefaults.standard.set(true, forKey: "skip_explainer")
            
            let view = storyboard.instantiateViewController(identifier: "scanner")
            navController.pushViewController(view, animated: true)
        }))
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: "Skip instructions"), style: .cancel))

        present(alert, animated: true)
    }
}
