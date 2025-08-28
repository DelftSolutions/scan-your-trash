//
//  SharableViewController.swift
//  TrashScan
//
//  Created by Max Maton on 27/08/2025.
//

import UIKit

class SharableViewController : UIViewController, ScannerStateDelegate {
    @IBOutlet weak var shareVideoButton: UIButton!
    
    var resultVideo: URL?
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        if let nav = navigationController as? ScannerNavigationController {
            nav.sendDataTo(viewController: self)
        }
    }
    
    @IBAction
    func shareVideo(_ sender: Any)
    {
        if let url = resultVideo {
            let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            present(activity, animated: true)
        }
    }
    
    func scannerVideoPreviewCreated(video: URL) {
    }
    
    func scannerRecycleTypeProvided(recycleType: String?) {
    }
    
    func scannerRecycleLogoProvided(recycleLogo: UIImage?) {
    }
    
    func scannerVideoResultCreated(video: URL) {
        resultVideo = video
        if var config = shareVideoButton?.configuration {
            config.showsActivityIndicator = false
            shareVideoButton.configuration = config
        }
        shareVideoButton.isEnabled = true
        shareVideoButton.setImage(UIImage(systemName: "square.and.arrow.up"), for: .normal)
    }
    
    func scannerAnalysisProgress(progress: Double) {
    }
}
