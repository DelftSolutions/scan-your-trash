//
//  ReviewViewController.swift
//  TrashScan
//
//  Created by Max Maton on 27/08/2025.
//

import UIKit
import AVKit

class ReviewViewController : UIViewController, ScannerStateDelegate
{
    @IBOutlet weak var symbolPictureView: UIImageView!
    @IBOutlet weak var videoPlaceholderView: UIImageView!
    @IBOutlet weak var symbolPreviewView: RecyclingCodeView!
    @IBOutlet weak var materialTypeTitle: UILabel!
    @IBOutlet weak var materialTypeText: UILabel!
    
    var videoPlayer =  AVPlayerViewController()
    var looper: AVPlayerLooper?
    var shareVideoURL: URL?

    override func viewDidLoad() {
        super.viewDidLoad()
        
        #if targetEnvironment(simulator)
        videoPlaceholderView.image = UIImage(named: "ScannerFallbackBase")
        videoPlaceholderView.isHidden = false
        #else
        if let placeholder = videoPlaceholderView {
            videoPlayer.updatesNowPlayingInfoCenter = false
            videoPlayer.allowsPictureInPicturePlayback = false
            videoPlayer.videoGravity = .resizeAspect
            videoPlayer.willMove(toParent: self)
            videoPlayer.view.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(videoPlayer.view)
            view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .top, relatedBy: .equal, toItem: placeholder, attribute: .top, multiplier: 1, constant: 0))
            view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .left, relatedBy: .equal, toItem: placeholder, attribute: .left, multiplier: 1, constant: 0))
            view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .right, relatedBy: .equal, toItem: placeholder, attribute: .right, multiplier: 1, constant: 0))
            view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .bottom, relatedBy: .equal, toItem: placeholder, attribute: .bottom, multiplier: 1, constant: 0))
            
            videoPlayer.speeds = [AVPlaybackSpeed(rate: 1.0, localizedName: "1x"), AVPlaybackSpeed(rate: 0.1, localizedName: "0.1x")]
            addChild(videoPlayer)
            videoPlayer.didMove(toParent: self)
        }
        #endif
        
        if let nav = navigationController as? ScannerNavigationController {
            nav.sendDataTo(viewController: self)
        }
    }
    
    func scannerVideoPreviewCreated(video: URL, previewImage: UIImage) {
        shareVideoURL = video
        
        let item = AVPlayerItem(url: video)
        let player = AVQueuePlayer(items: [])
        looper = AVPlayerLooper(player: player, templateItem: item)
        videoPlayer.player = player
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.play()
    }

    func scannerRecycleTypeProvided(recycleType: String?) {
        symbolPreviewView?.recyclingCode = recycleType ?? ""
        
        guard let recycleType = recycleType else { return }
        guard let casted = Int(recycleType) else { return }

        guard let fetched = RecyclingCode.europeanCodes[casted] else { return }
        
        symbolPreviewView?.recyclingIdentifier = fetched.label
        
        let titleTemplate = NSLocalizedString("%@ found!", comment: "First %@ is the material type")
        let textTemplate = NSLocalizedString("Looks like you found some %@.\n\n%@", comment: "First %@ is the material type, second %@ is the recyclability info")
        
        materialTypeTitle?.text = String(format: titleTemplate, fetched.description)
        materialTypeText?.text = String(format: textTemplate, fetched.description, fetched.recyclability)
    }
    
    func scannerRecycleLogoProvided(recycleLogo: UIImage?) {
        if let image = recycleLogo {
            symbolPictureView?.image = recycleLogo
        
            if let aspectConstraint = symbolPictureView?.constraints.first(where: { $0.identifier == "aspect" }) {
                let newMultiplier = image.size.width / image.size.height
                let newAspect = NSLayoutConstraint(item: aspectConstraint.firstItem as Any, attribute: aspectConstraint.firstAttribute, relatedBy: aspectConstraint.relation, toItem: aspectConstraint.secondItem, attribute: aspectConstraint.secondAttribute, multiplier: newMultiplier, constant: aspectConstraint.constant)
                newAspect.identifier = "aspect"
                aspectConstraint.isActive = false
                newAspect.isActive = true
            }
        }
    }
    
    func scannerVideoResultCreated(video: URL) {
        // Nothing
    }
    
    func scannerAnalysisProgress(progress: Double) {
        // Nothing
    }
}
