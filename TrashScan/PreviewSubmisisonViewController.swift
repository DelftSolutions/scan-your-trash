//
//  PreviewSubmisisonViewController.swift
//  TrashScan
//
//  Created by Max Maton on 25/06/2025.
//

import UIKit
import AVKit

protocol PreviewSubmissionViewControllerDelegate
{
    func requestMetadataViewDidClose(_ viewController: PreviewSubmisisonViewController)
    
    func requestMetadataViewDidComplete(_ viewController: PreviewSubmisisonViewController)
}

class PreviewSubmisisonViewController: UIViewController {
    @IBOutlet var videoPlayerPlaceholder: UIView!
    var videoPlayer =  AVPlayerViewController()
    var test: AVQueuePlayer!
    var delegate: PreviewSubmissionViewControllerDelegate?
    var looper: AVPlayerLooper?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        videoPlayer.allowsPictureInPicturePlayback = false
        videoPlayer.videoGravity = .resizeAspect
        videoPlayer.willMove(toParent: self)
        videoPlayer.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(videoPlayer.view)
        view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .top, relatedBy: .equal, toItem: videoPlayerPlaceholder, attribute: .top, multiplier: 1, constant: 0))
        view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .left, relatedBy: .equal, toItem: videoPlayerPlaceholder, attribute: .left, multiplier: 1, constant: 0))
        view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .right, relatedBy: .equal, toItem: videoPlayerPlaceholder, attribute: .right, multiplier: 1, constant: 0))
        view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .bottom, relatedBy: .equal, toItem: videoPlayerPlaceholder, attribute: .bottom, multiplier: 1, constant: 0))
        
        videoPlayer.speeds = [AVPlaybackSpeed(rate: 1.0, localizedName: "1x"), AVPlaybackSpeed(rate: 0.1, localizedName: "0.1x")]
        addChild(videoPlayer)
        videoPlayer.didMove(toParent: self)
    }
    
    func setVideo(url: URL) {
        let item = AVPlayerItem(url: url)
        let player = AVQueuePlayer(items: [])
        looper = AVPlayerLooper(player: player, templateItem: item)
        videoPlayer.player = player
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.play()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        if let presentation = sheetPresentationController {
            presentation.prefersGrabberVisible = true
        }
    }
}
