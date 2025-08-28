//
//  CompletedViewController.swift
//  TrashScan
//
//  Created by Max Maton on 28/08/2025.
//

import UIKit

class CompletedViewController: SharableViewController {
    override func viewDidAppear(_ animated: Bool) {
        if let nav = navigationController {
            var controller: [UIViewController] = []
            for vc in nav.viewControllers {
                controller.append(vc)
                if vc is ScannerViewController {
                    break
                }
            }
            controller.append(self)
            
            nav.viewControllers = controller
        }
    }
    
    @IBAction func backToScanner() {
        navigationController?.popViewController(animated: true)
    }
}
