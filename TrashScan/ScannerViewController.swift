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
    @IBOutlet weak var recordButton: UIButton!
    @IBOutlet weak var recordPlaceholder: UIView!
    @IBOutlet weak var activityIndicator: UIActivityIndicatorView!
    var scanner: Scanner!
    var heavyFeedbackGenerator: UIImpactFeedbackGenerator!
    var lightFeedbackGenerator: UIImpactFeedbackGenerator!
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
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
        
        scanner = Scanner()
        
        scanner.delegate = self
        scanner.start()
        renderView.device = MTLCreateSystemDefaultDevice()
        renderView.delegate = scanner!.visualizer
        scanner!.visualizer.recordButton = recordPlaceholder
    }
    
    func failInitialization(message: String) {
        let controller = UIAlertController(title: "Error", message: message, preferredStyle: .alert);
        controller.addAction(UIAlertAction(title: "OK", style: .default, handler: { action in
            //TODO: start from scratch?
        }))
    }
    
    @IBAction func onRecordButtonPressed(_ sender: Any) {
        if (scanner.recording)
        {
            scanner.stopRecord();
        } else {
            scanner.startRecord();
        }
    }
    
    func onTrackingStateChanged(state: ARCamera.TrackingState) {
        if (state == .normal)
        {
            recordButton.isEnabled = true;
        } else {
            recordButton.isEnabled = false;
        }
    }
    
    func onRecordingStartFailed() {
        //Maybe shake button too?
        heavyFeedbackGenerator.impactOccurred()
    }
    
    func onRecordingProcessing() {
        activityIndicator.startAnimating()
    }

    override func viewDidDisappear(_ animated: Bool) {
        scanner!.stop();
    }
    
    override func viewDidAppear(_ animated: Bool) {
        scanner.start();
    }
    
    func onRecordingForciblyStopped() {
        lightFeedbackGenerator.impactOccurred()
    }
    
    func onRequestMetadata() {
        
        let nibContents = Bundle.main.loadNibNamed("RequestMetadataView", owner: self, options: nil)!
        
        let viewController = nibContents[0] as! RequestMetadataViewController
        viewController.delegate = self
        self.present(viewController, animated: true)
        
        activityIndicator.stopAnimating()
    }
    
    func requestMetadataViewDidClose(_ viewController: RequestMetadataViewController) {
        scanner.start()
    }
    
    func requestMetadataViewDidComplete(_ viewController: RequestMetadataViewController, plasticType: String, image: UIImage?) {
        scanner.setMetadata(recycleType: plasticType, recycleLogo: image)
        
        let nibContents = Bundle.main.loadNibNamed("PreviewSubmissionView", owner: self, options: nil)!
        
        let newViewController = nibContents[0] as! PreviewSubmisisonViewController
        newViewController.delegate = self
        if let url = scanner.previewUrl {
            newViewController.setVideo(url: url)
        }
        viewController.dismiss(animated: true) {
            self.present(newViewController, animated: true)
        }

    }
    
    func requestMetadataViewDidClose(_ viewController: PreviewSubmisisonViewController) {
        
    }
    
    func requestMetadataViewDidComplete(_ viewController: PreviewSubmisisonViewController) {
        
    }
}

