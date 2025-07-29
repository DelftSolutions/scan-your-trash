//
//  ViewController.swift
//  TrashScan
//
//  Created by Max Maton on 19/05/2025.
//

import UIKit
import MetalKit
import AVKit
import CoreLocation
import ARKit

class ScannerViewController: UIViewController, ScannerDelegate, RequestMetadataViewControllerDelegate, PreviewSubmissionViewControllerDelegate {
    @IBOutlet weak var renderView: MTKView!
    @IBOutlet weak var recordButton: UIView!
    @IBOutlet weak var activityIndicator: UIActivityIndicatorView!
    @IBOutlet weak var pandaHead: UIImageView!
    var scanner: Scanner!
    var heavyFeedbackGenerator: UIImpactFeedbackGenerator!
    var lightFeedbackGenerator: UIImpactFeedbackGenerator!
    
    weak var previewViewController: PreviewSubmisisonViewController?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        print("viewDidLoad")
        
        if #available(iOS 17.5, *) {
            heavyFeedbackGenerator = UIImpactFeedbackGenerator(style: .heavy, view: self.view)
            lightFeedbackGenerator = UIImpactFeedbackGenerator(style: .medium, view: self.view)
        } else {
            heavyFeedbackGenerator = UIImpactFeedbackGenerator(style: .heavy)
            lightFeedbackGenerator = UIImpactFeedbackGenerator(style: .medium)
        }
        heavyFeedbackGenerator.prepare()
        lightFeedbackGenerator.prepare()
        
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            // The user has previously granted access to the camera
            break
            
        case .notDetermined:
            /*
             The user has not yet been presented with the option to grant video access
             We suspend the session queue to delay session setup until the access request has completed
             */
            AVCaptureDevice.requestAccess(for: .video, completionHandler: { granted in
                DispatchQueue.main.async {
                    self.viewDidLoad()
                }
            })
            break;
            
        default:
            // Unauthorized, shoudn't have gotten here
            return;
        }
        
        self.scanner = Scanner()
            
        self.scanner.delegate = self
        self.renderView.device = MTLCreateSystemDefaultDevice()
        self.renderView.delegate = self.scanner!.visualizer
        self.scanner!.visualizer.recordButton = self.recordButton
    }
    
    @IBAction func onRecordButtonPressed(_ sender: Any) {
        if (scanner.recording)
        {
            recordButton.accessibilityLabel = "Record"
            scanner.stopRecord();
        } else {
            recordButton.accessibilityLabel = "Stop"
            scanner.startRecord();
        }
    }
    
    func onRecordingStartFailed() {
        recordButton.accessibilityLabel = "Record"
        heavyFeedbackGenerator.impactOccurred()
    }
    
    func onRecordingProcessing() {
        
    }
    
    func onScannerInitialized() {
        activityIndicator.stopAnimating()
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        print("viewDidDisappear")
        scanner.stop();
    }
    
    override func viewDidAppear(_ animated: Bool) {
        print("viewDidAppear")
        scanner.start();
    }
    
    func previewViewDidClose(_ viewController: PreviewSubmisisonViewController) {
        print("preview view closed")
    }
    
    func onRecordingForciblyStopped() {
        recordButton.accessibilityLabel = "Record"
        lightFeedbackGenerator.impactOccurred()
    }
    
    func onRequestMetadata() {
        let nibContents = Bundle.main.loadNibNamed("RequestMetadataView", owner: self, options: nil)!
        
        let viewController = nibContents[0] as! RequestMetadataViewController
        viewController.delegate = self
        if let navController = navigationController {
            navController.pushViewController(viewController, animated: true)
        }
    }
    
    func requestMetadataViewDidClose(_ viewController: RequestMetadataViewController) {
    }
    
    func requestMetadataViewDidComplete(_ viewController: RequestMetadataViewController, plasticType: String, image: UIImage?) {
        let nibContents = Bundle.main.loadNibNamed("PreviewSubmissionView", owner: self, options: nil)!
        
        let newViewController = nibContents[0] as! PreviewSubmisisonViewController
        newViewController.delegate = self
        if let url = scanner.previewUrl {
            newViewController.setVideo(url: url, sampleDescription: RecyclingCode.create(fromString: plasticType))
        }
        previewViewController = newViewController
        if let navController = navigationController {
            navController.pushViewController(newViewController, animated: true)
        }
        
        Task {
            await scanner.writeMetadata(recycleType: plasticType, recycleLogo: image)
        }
    }
    
    func onVideoWritingProgress(progress: Double) {
        if let controller = previewViewController {
            controller.onVideoWritingProgress(progress: progress)
        }
    }
    
    func onVideoWritten(video: URL) {
        if let controller = previewViewController {
            controller.onVideoWritten(video: video)
        }
    }
    
    func onScannerState(state: ScannerState) {
        switch (state)
        {
        case .initializing:
            pandaHead.image = UIImage(named: "Panda_wink_cropped")
            break
        case .ready:
            pandaHead.image = UIImage(named: "Panda_normal_cropped")
            break
        case .excessiveMotion:
            pandaHead.image = UIImage(named: "Panda_excessiveMotion_cropped")
            break
        case .insufficientFeatures:
            pandaHead.image = UIImage(named: "Panda_insufficientFeatures_cropped")
            break
        case .notAvailable:
            pandaHead.image = UIImage(named: "Panda_notAvailable_cropped")
            break
        }
    }
}
