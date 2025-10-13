//
//  SharableViewController.swift
//  TrashScan
//
//  Created by Max Maton on 27/08/2025.
//

import UIKit
import LinkPresentation
import UniformTypeIdentifiers

class SharableViewController : UIViewController, ScannerStateDelegate, UIActivityItemSource {
    
    @IBOutlet weak var shareVideoButton: UIButton!
    @IBOutlet weak var shareVideoSpinner: UIActivityIndicatorView?
    
    var resultVideo: URL?
    var previewImage: UIImage?
    var typeDescription: RecyclingCode?
    
    #if targetEnvironment(simulator)
    override func viewDidLoad() {
        super.viewDidLoad()
        
        shareVideoSpinner?.isHidden = true
        shareVideoButton.isEnabled = true
        shareVideoButton.setImage(UIImage(systemName: "square.and.arrow.up"), for: .normal)
    }
    #endif
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        
        shareVideoButton?.isHidden = false

        if let nav = navigationController as? ScannerNavigationController {
            nav.sendDataTo(viewController: self)
        }
    }
    
    func activityViewControllerPlaceholderItem(_ activityViewController: UIActivityViewController) -> Any {
        return previewImage ?? UIImage()
    }
    
    func activityViewController(_ activityViewController: UIActivityViewController, itemForActivityType activityType: UIActivity.ActivityType?) -> Any? {
        return resultVideo
    }
    func activityViewControllerLinkMetadata(_ activityViewController: UIActivityViewController) -> LPLinkMetadata? {
        guard let image = previewImage else { return nil }
        let metadata = LPLinkMetadata()

        metadata.title = "Captured sample (\(typeDescription?.description ?? "Unknown"))"
        metadata.originalURL = resultVideo
        metadata.url = resultVideo
        metadata.imageProvider = NSItemProvider(item: image.jpegData(compressionQuality: 0.8)! as NSData, typeIdentifier: UTType.jpeg.identifier)
        metadata.iconProvider = NSItemProvider(item: image.jpegData(compressionQuality: 0.4)! as NSData, typeIdentifier: UTType.jpeg.identifier)

        return metadata
    }

    @IBAction
    func shareVideo(_ sender: Any)
    {
        guard resultVideo != nil else { return }

        let activity = UIActivityViewController(activityItems: [self], applicationActivities: nil)
        present(activity, animated: true)
    }
    
    func scannerVideoPreviewCreated(video: URL, previewImage: UIImage) {
        self.previewImage = previewImage
    }
    
    func scannerRecycleTypeProvided(recycleType: String?) {
        guard let str = recycleType else { return }
        guard let integer = Int(str) else { return }
        guard let lookup = RecyclingCode.europeanCodes[integer] else { return }
        
        typeDescription = lookup
    }
    
    func scannerRecycleLogoProvided(recycleLogo: UIImage?) {
    }
    
    func scannerVideoResultCreated(video: URL) {
        resultVideo = video
        shareVideoSpinner?.isHidden = true
        shareVideoButton.isEnabled = true
        shareVideoButton.setImage(UIImage(systemName: "square.and.arrow.up"), for: .normal)
    }
    
    func scannerAnalysisProgress(progress: Double) {
    }
}
