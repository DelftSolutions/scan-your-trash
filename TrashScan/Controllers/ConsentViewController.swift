//
//  ConsentViewController.swift
//  TrashScan
//
//  Created by Max Maton on 27/08/2025.
//

import UIKit
import Network

class ConsentViewController: SharableViewController {
    
    @IBOutlet weak var consentToggle: UISwitch!
    @IBOutlet weak var continueButton: UIButton!
    
    @IBAction func consentToggleValueChanged(_ sender: Any) {
        continueButton.isEnabled = consentToggle.isOn
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let navController = self.navigationController as? ScannerNavigationController {
            navController.startAnalysis();
        }
    }
}
