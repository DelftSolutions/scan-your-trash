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

class ScannerViewController: UIViewController, ScannerViewDelegate {
    @IBOutlet weak var renderView: MTKView!
    @IBOutlet weak var recordButton: UIView!
    @IBOutlet weak var activityIndicator: UIActivityIndicatorView!
    @IBOutlet weak var pandaHead: UIImageView!
    @IBOutlet weak var speechBubble: SpeechBubbleView?
    @IBOutlet weak var errorIcon: UIImageView?
    @IBOutlet weak var errorTitleLabel: UILabel?
    @IBOutlet weak var errorBodyLabel: UILabel?

    var scanner: Scanner!
    var heavyFeedbackGenerator: UIImpactFeedbackGenerator!
    var lightFeedbackGenerator: UIImpactFeedbackGenerator!
    var animatingSpeechTowards: Bool?
    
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
        
            
        self.scanner.viewDelegate = self
        self.renderView.device = MTLCreateSystemDefaultDevice()
        self.renderView.delegate = self.scanner!.visualizer
        self.scanner!.visualizer.recordButton = self.recordButton
        #if targetEnvironment(simulator)
        self.scanner!.visualizer.fallbackImage = UIImage(named: "ScannerFallbackOverlay")
        onScannerInitialized()
        onScannerState(state: .ready)
        self.scanner!.visualizer.canRecord = true
        #endif
    }
    
    @IBAction func onRecordButtonPressed(_ sender: Any) {
        #if targetEnvironment(simulator)
        performSegue(withIdentifier: "on_complete", sender: self)
        #endif
        if (scanner.recording)
        {
            recordButton.accessibilityLabel = NSLocalizedString("Record", comment: "Record button")
            scanner.stopRecord();
        } else {
            recordButton.accessibilityLabel = NSLocalizedString("Stop", comment: "Record button")
            scanner.startRecord();
        }
    }
    
    func onRecordingStartFailed() {
        recordButton.accessibilityLabel = NSLocalizedString("Record", comment: "Record button")
        heavyFeedbackGenerator.impactOccurred()
    }
    
    func onScannerInitialized() {
        activityIndicator.stopAnimating()
    }
    
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        scanner.stop()
        
        if let nav = navigationController as? ScannerNavigationController {
            if let task = nav.analysisTask {
                task.cancel()
            }
        }
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        print("viewDidDisappear")
        scanner.stop();
    }
    
    override func viewDidAppear(_ animated: Bool) {
        print("viewDidAppear")
        if let nav = navigationController as? ScannerNavigationController {
            scanner.analysisDelegate = nav
            nav.scanner = scanner
        }
        
        scanner.start();
    }
    
    func onRecordingForciblyStopped() {
        recordButton.accessibilityLabel = NSLocalizedString("Record", comment: "Record button")
        lightFeedbackGenerator.impactOccurred()
    }
    
    func onScannerState(state: ScannerState) {
        
        let shouldBeVisible = state != .ready
        if let dir = animatingSpeechTowards {
            if (dir != shouldBeVisible) {
                speechBubble?.layer.removeAllAnimations()
                animatingSpeechTowards = shouldBeVisible
                UIView.animate(withDuration: 0.4, animations: { self.speechBubble?.isHidden = !shouldBeVisible }) { _ in
                    self.animatingSpeechTowards = nil
                }
            }
        } else {
            animatingSpeechTowards = shouldBeVisible
            UIView.animate(withDuration: 0.4, animations: { self.speechBubble?.isHidden = !shouldBeVisible }) { _ in
                self.animatingSpeechTowards = nil
            }
        }
        
        switch (state)
        {
        case .initializing:
            pandaHead.image = UIImage(named: "Panda_wink_cropped")
            errorIcon?.image = UIImage(named: "ProcessingIcon")
            errorTitleLabel?.text = NSLocalizedString("Finding object", comment: "Scanner state")
            errorBodyLabel?.text = NSLocalizedString("Please point the camera at the object", comment: "")
            break
        case .ready:
            pandaHead.image = UIImage(named: "Panda_normal_cropped")
            break
        case .excessiveMotion:
            pandaHead.image = UIImage(named: "Panda_excessiveMotion_cropped")
            errorIcon?.image = UIImage(named: "WarningIcon")
            errorTitleLabel?.text = NSLocalizedString("Too much motion", comment: "Scanner state")
            errorBodyLabel?.text = NSLocalizedString("Please hold the camera steady", comment: "")
            break
        case .insufficientFeatures:
            pandaHead.image = UIImage(named: "Panda_insufficientFeatures_cropped")
            errorIcon?.image = UIImage(named: "WarningIcon")
            errorTitleLabel?.text = NSLocalizedString("Unable to track the object", comment: "Scanner state")
            errorBodyLabel?.text = NSLocalizedString("Try moving the object to somewhere with more contrast / light", comment: "")
            break
        case .notAvailable, .saveFailed:
            pandaHead.image = UIImage(named: "Panda_notAvailable_cropped")
            errorIcon?.image = UIImage(named: "WarningIcon")
            errorTitleLabel?.text = NSLocalizedString("Unable to create sample", comment: "Scanner state")
            errorBodyLabel?.text = NSLocalizedString("We failed to save the sample", comment: "")
            break
        }
    }
    
    @IBAction func unwindToScanner(segue: UIStoryboardSegue) {
        // Used by other views to segue back to here, don't remove
    }
    
    @IBAction func openInstructions() {
        guard let nav = navigationController else { return }
        guard let storyboard = storyboard else { return }
        
        let instructionController = storyboard.instantiateViewController(withIdentifier: "instructions_start")
        nav.viewControllers = [nav.viewControllers[0], instructionController, self]
        nav.popViewController(animated: true)
    }
    
    func onScanFinished(preview: URL) {
        guard let nav = navigationController as? ScannerNavigationController else { return }
        
        nav.setVideoPreview(scanner: scanner, video: preview, image: scanner.objectPicture!)

        performSegue(withIdentifier: "on_complete", sender: self)
    }
}
