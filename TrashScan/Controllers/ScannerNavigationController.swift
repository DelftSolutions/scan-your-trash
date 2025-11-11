//
//  ScannerNavigationController.swift
//  TrashScan
//
//  Created by Max Maton on 11/08/2025.
//

import UIKit
import AVKit
import CoreLocation

protocol ScannerStateDelegate {
    func scannerVideoPreviewCreated(video: URL, previewImage: UIImage)
    func scannerVideoResultCreated(video: URL)
    func scannerRecycleTypeProvided(recycleType: String?)
    func scannerRecycleLogoProvided(recycleLogo: UIImage?)
    func scannerAnalysisProgress(progress: Double)
}

class ScannerNavigationController : UINavigationController {
    var scanner: Scanner?
    var analysisTask: Task<[ContainerWriter.AnalysisSample], any Error>?
    var writeMetadataTask: Task<Void, any Error>?
    var previewVideo: URL?
    var previewImage: UIImage?
    var resultVideo: URL?
    var recycleTypeProvided = false
    var recycleType: String?
    var recycleLogoProvided = false
    var recycleLogo: UIImage?
    var analysisProgress: Double?
    var didSavePreview: Bool = false
    
    let locationManager = CLLocationManager()
    
    func needsPermissions() -> Bool {
        if AVCaptureDevice.authorizationStatus(for: .video) != .authorized {
            return true
        }
        if locationManager.authorizationStatus == .notDetermined {
            return true
        }
        return false
    }
    
    func pushNextPermissionController()
    {
        guard let storyboard = storyboard else { return }
     
        if AVCaptureDevice.authorizationStatus(for: .video) != .authorized {
            let view = storyboard.instantiateViewController(withIdentifier: "camera_permission")
            pushViewController(view, animated: true)
            return
        }
        
        if locationManager.authorizationStatus == .notDetermined {
            let view = storyboard.instantiateViewController(withIdentifier: "location_permission")
            pushViewController(view, animated: true)
            return
        }
        
        print("Failed to push permission controller")
    }
    
    func sendDataTo(viewController: ScannerStateDelegate)
    {
        if let video = previewVideo, let image = previewImage {
            viewController.scannerVideoPreviewCreated(video: video, previewImage: image)
        }
        
        if recycleTypeProvided {
            viewController.scannerRecycleTypeProvided(recycleType: recycleType)
        }
        
        if recycleLogoProvided {
            viewController.scannerRecycleLogoProvided(recycleLogo: recycleLogo)
        }
        
        if let video = resultVideo {
            viewController.scannerVideoResultCreated(video: video)
        }
        
        if let analysisProgress = analysisProgress {
            viewController.scannerAnalysisProgress(progress: analysisProgress)
        }
    }
    
    func setVideoPreview(scanner: Scanner, video: URL, image: UIImage)
    {
        previewVideo = video
        previewImage = image
        recycleTypeProvided = false
        recycleType = nil
        recycleLogoProvided = false
        recycleLogo = nil
        resultVideo = nil
        
        viewControllers.forEach {
            guard let delegate = $0 as? ScannerStateDelegate else { return }
            
            delegate.scannerVideoPreviewCreated(video: video, previewImage: image)
        }
        
        analysisProgress = nil
        analysisTask = nil
        didSavePreview = false
    }
    
    func setVideoResult(video: URL)
    {
        resultVideo = video
        
        viewControllers.forEach {
            guard let delegate = $0 as? ScannerStateDelegate else { return }
            
            delegate.scannerVideoResultCreated(video: video)
        }
    }

    func setRecycleType(recycleType: String?)
    {
        self.recycleTypeProvided = true
        self.recycleType = recycleType
        
        viewControllers.forEach {
            guard let delegate = $0 as? ScannerStateDelegate else { return }
            
            delegate.scannerRecycleTypeProvided(recycleType: recycleType)
        }
        
        tryWriteMetadata()
    }
    
    func setRecycleLogo(recycleLogo: UIImage?)
    {
        self.recycleLogo = recycleLogo
        self.recycleLogoProvided = true
        
        viewControllers.forEach {
            guard let delegate = $0 as? ScannerStateDelegate else { return }
            
            delegate.scannerRecycleLogoProvided(recycleLogo: recycleLogo)
        }
        
        tryWriteMetadata()
    }
    
    func tryWriteMetadata()
    {
        guard recycleTypeProvided else { return }
        guard recycleLogoProvided else { return }
        guard let scanner = scanner else { return }

        writeMetadataTask = nil
        if let analysisTask {
            writeMetadataTask = Task {
                await scanner.containerWriter!.writeMetadata(previewImage: previewImage!, recycleType: recycleType ?? "", recycleLogo: recycleLogo, analysis: analysisTask, delegate: scanner)
            }
        }
    }
    
    func setAnalysisProgress(_ progress: Double)
    {
        self.analysisProgress = progress
        
        viewControllers.forEach {
            guard let delegate = $0 as? ScannerStateDelegate else { return }
            
            delegate.scannerAnalysisProgress(progress: progress)
        }
    }
    
    func startAnalysis()
    {
        guard recycleTypeProvided else { return }
        guard recycleLogoProvided else { return }
        guard analysisTask == nil else { return }
        guard let scanner else { return }

        analysisTask = scanner.containerWriter!.analyzeRecordedData(delegate: scanner)
        if writeMetadataTask == nil {
            writeMetadataTask = Task {
                await scanner.containerWriter!.writeMetadata(previewImage: previewImage!, recycleType: recycleType ?? "", recycleLogo: recycleLogo, analysis: analysisTask!, delegate: scanner)
            }
        }
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(applicationDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(
            self,
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
    }

    @objc private func applicationDidBecomeActive() {
        guard let analysisTask else { return }

        if (analysisProgress ?? 0 < 1)
        {
            analysisTask.cancel()
            self.analysisTask = nil
            startAnalysis()
        }
    }
}
