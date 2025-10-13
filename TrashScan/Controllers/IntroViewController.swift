//
//  IntroViewController.swift
//  TrashScan
//
//  Created by Max Maton on 13/10/2025.
//

import UIKit

class IntroViewController : SkippableViewController {
    @IBOutlet weak var animationView: UIImageView!
    
    var animation: [UIImage]?
    var hasAnimated = false
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        animation = [
            UIImage.init(named: "ScanYourTrash_Animation_v3_00"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_01"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_02"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_03"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_04"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_05"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_06"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_07"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_08"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_09"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_10"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_11"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_12"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_13"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_14"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_15"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_16"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_17"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_18"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_19"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_20"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_21"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_22"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_23"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_24"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_25"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_26"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_27"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_28"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_29"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_30"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_31"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_32"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_33"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_34"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_35"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_36"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_37"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_38"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_39"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_40"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_41"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_42"),
            UIImage.init(named: "ScanYourTrash_Animation_v3_43"),
        ].compactMap { $0 }
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        if (!hasAnimated && animation?.count ?? 0 > 0) {
            hasAnimated = true
            animationView.image = animation!.last
            animationView.animationImages = animation
            animationView.animationDuration = Double(animation!.count) * (1.0 / 20.0)
            animationView.animationRepeatCount = 1
            animationView.startAnimating( )
        }
    }
}
