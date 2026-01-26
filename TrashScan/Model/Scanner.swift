//
//  Scanner.swift
//  TrashScan
//
//  Created by Max Maton on 20/05/2025.
//

import AVKit
import ARKit
import VisionKit
import Sentry

enum ScannerError : Error
{
    case runtimeError(String)
}

enum ScannerState
{
    case initializing
    case ready
    case notAvailable
    case excessiveMotion
    case insufficientFeatures
    case saveFailed
}

protocol ScannerViewDelegate : AnyObject
{
    func onScannerInitialized()
    func onRecordingStartFailed()
    func onRecordingForciblyStopped()
    func onScannerState(state: ScannerState)
    func onScanFinished(preview: URL)
}

class Scanner : NSObject, ARSessionDelegate, ContainerWriterDelegate, CLLocationManagerDelegate, AnalysisProgressDelegate, MetadataWriterProgressDelegate
{
    var maxRecordDuration: TimeInterval {
        let limit = UserDefaults.standard.double(forKey: "video_length_limit_preference")
        return max(2.0, min(10.0, limit > 0 ? limit : 10.0))
    }
    
    var cameraTracker: ARSession!
    var scannerStateOverride: ScannerState?
    let arConfig = ARWorldTrackingConfiguration()
    let visualizer = ScannerVisualizer()
    let locationManager = CLLocationManager()
    let raycastInterval: TimeInterval = 0.1
    var recording = false;
    var subjectAnchor: ARAnchor? = nil
    var viewDelegate: ScannerViewDelegate? = nil
    var lastScannerState: ScannerState = .notAvailable
    var recordVisionRequest: VNImageRequestHandler? = nil
    var trackingStartTimestamp: TimeInterval? = nil
    var recordingStartTimestamp: TimeInterval? = nil
    var invalidStateStart: TimeInterval? = nil
    var currentCenterPoint: CGPoint? = nil
    var barcodeDetectionInFlight = false
    var containerWriter: ContainerWriter? = nil
    var lastRaycast: TimeInterval? = nil
    var previewUrl: URL?
    var hasSignaledInitialization: Bool = false
    var hasStarted = false
    let serialQueue = DispatchQueue(label: "Scanner")
    var multiplexDelegator: ScannerStateDelegate?
    var objectPicture: UIImage?
    
    weak var analysisDelegate: ScannerNavigationController?

    override init() {
        super.init()
        
        locationManager.delegate = self
    }
    
    func start() {
        serialQueue.async { [self] in
            print("start")
            if hasStarted {
                print("already running")
                return
            }
            hasStarted = true
            lastRaycast = nil
            
            if #available(iOS 16.0, *) {
                if let hiResFormat = ARWorldTrackingConfiguration.recommendedVideoFormatFor4KResolution
                {
                    arConfig.videoFormat = hiResFormat
                }
                arConfig.videoHDRAllowed = true
            }
            if ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
            {
                arConfig.frameSemantics.insert(.sceneDepth)
            }
            arConfig.isAutoFocusEnabled = true
            arConfig.worldAlignment = .gravityAndHeading
            if ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
            {
                arConfig.sceneReconstruction = .mesh
            }
            arConfig.planeDetection = [.horizontal, .vertical]
            
            cameraTracker = ARSession()
            cameraTracker.delegate = self
            cameraTracker.delegateQueue = serialQueue
            visualizer.session = cameraTracker
            cameraTracker.run(arConfig, options: [.resetTracking, .removeExistingAnchors, .resetSceneReconstruction, .stopTrackedRaycasts])
            
            locationManager.startUpdatingLocation()
        }
    }
    
    func stop()
    {
        serialQueue.async { [self] in
            print("stop")
            if !hasStarted
            {
                return
            }
            hasStarted = false
            locationManager.stopUpdatingLocation()
            
            cameraTracker.pause()
            cameraTracker.run(arConfig, options: [.resetTracking, .removeExistingAnchors, .resetSceneReconstruction, .stopTrackedRaycasts])
            cameraTracker.pause()
            visualizer.session = nil
            cameraTracker = nil
            
            // Make sure we don't release memory that's in use
            let _ = visualizer.inFlightSemaphore.wait(timeout: DispatchTime.distantFuture)
            visualizer.releaseMemory()
        }
    }
    
    func startRecord()
    {
        serialQueue.async { [self] in
            guard let center = currentCenterPoint else
            {
                if let delegate = viewDelegate {
                    delegate.onRecordingStartFailed()
                }
                return;
            }
            startRecordingAt(screenPos: CGPoint(x: center.x * 2 - 1, y: center.y * 2 - 1))
        }
    }
        
    func startRecordingAt(screenPos: CGPoint)
    {
        guard let frame = cameraTracker.currentFrame else {
            return
        }
        
        
        guard subjectAnchor != nil else {
            if let delegate = viewDelegate {
                DispatchQueue.main.async {
                    delegate.onRecordingForciblyStopped()
                }
            }
            return
        }
        let worldPos = subjectAnchor!.transform.columns.3
        
        guard let saliency = visualizer.lastObjectSaliency?.pixelBuffer else {
            if let delegate = viewDelegate {
                DispatchQueue.main.async {
                    delegate.onRecordingForciblyStopped()
                }
            }
            return
        }
        
        let colorWidth = CVPixelBufferGetWidth(frame.capturedImage)
        let colorHeight = CVPixelBufferGetHeight(frame.capturedImage)
        let colorSize = Int(Double(min(colorWidth, colorHeight)) * 0.6)
        let colorRect = CGRect(x: (colorWidth - colorSize) / 2, y: (colorHeight - colorSize) / 2, width: colorSize, height: colorSize)

        let saliencyWidth = CGFloat(CVPixelBufferGetWidth(saliency))
        let saliencyHeight = CGFloat(CVPixelBufferGetHeight(saliency))
        let saliencyRect = CGRect(x: colorRect.minX / CGFloat(colorWidth) * saliencyWidth, y: colorRect.minY / CGFloat(colorHeight) * saliencyHeight, width: colorRect.width / CGFloat(colorWidth) * saliencyWidth, height: colorRect.height / CGFloat(colorHeight) * saliencyHeight)
        
        let ciColorImage = CIImage(cvPixelBuffer: frame.capturedImage).cropped(to: colorRect)
        let ciClearImage = CIImage.clear.cropped(to: colorRect)
        let ciAlphaImage = CIImage(cvPixelBuffer: saliency)
            .cropped(to: saliencyRect)
            .samplingNearest()
            .transformed(by: CGAffineTransform(scaleX: colorRect.width / saliencyRect.width, y: colorRect.height / saliencyRect.height))

        let filter = CIFilter(name: "CIBlendWithMask")!
        filter.setValue(ciColorImage, forKey: kCIInputImageKey)
        filter.setValue(ciClearImage, forKey: kCIInputBackgroundImageKey)
        filter.setValue(ciAlphaImage, forKey: kCIInputMaskImageKey)
        objectPicture = UIImage(ciImage: filter.outputImage!.oriented(.right))

        do {
            containerWriter = try ContainerWriter(lastFrame: frame, saliency: saliency, location: locationManager.location?.coordinate, depthEnabled: arConfig.frameSemantics.contains(.sceneDepth) && frame.sceneDepth != nil, targetWorldPosition: SIMD3<Float>(worldPos.x, worldPos.y, worldPos.z))
        } catch {
            Sentry.SentrySDK.capture(error: error)
            scannerStateOverride = .saveFailed
            if let delegate = viewDelegate {
                DispatchQueue.main.async {
                    delegate.onRecordingForciblyStopped()
                }
            }
            return;
        }
        if containerWriter == nil
        {
            if let delegate = viewDelegate {
                DispatchQueue.main.async {
                    delegate.onRecordingForciblyStopped()
                }
            }
            stopRecord();
            return
        }
        containerWriter!.delegate = self
        recording = true
        visualizer.isRecording = true
        recordingStartTimestamp = frame.timestamp
    }
    
    func stopRecord()
    {
        serialQueue.async { [self] in
            recording = false
            subjectAnchor = nil
            currentCenterPoint = nil
            visualizer.trackingPosition = nil
            visualizer.lastObjectSaliency = nil
            recordingStartTimestamp = nil
            visualizer.isRecording = false
            cameraTracker.run(arConfig, options: [.resetTracking, .removeExistingAnchors, .resetSceneReconstruction, .stopTrackedRaycasts])
            if let container = containerWriter {
                Task { @MainActor in
                    container.stopRecording(callback: {url in
                        Task { @MainActor in
                            self.previewUrl = container.previewURL
                            if let delegate = self.viewDelegate {
                                self.hasStarted = false
                                self.cameraTracker.pause()
                                delegate.onScanFinished(preview: url)
                            }
                        }
                    })
                }
            }
        }
    }

    static func cameraPosition(from worldPos: SIMD4<Float>, in camera: ARCamera) -> CGPoint
    {
        let viewMatrix = camera.viewMatrix(for: .portrait);
        let projectionMatrix = camera.projectionMatrix(for: .portrait, viewportSize: CGSize(width: camera.imageResolution.height, height: camera.imageResolution.width), zNear: 0.01, zFar: 1000.0)
        let viewAnchorPos = matrix_multiply(viewMatrix, worldPos)
        let unprojectedAnchorPos = matrix_multiply(projectionMatrix, viewAnchorPos);
        let projectedAnchorPos = CGPoint(x: Double(unprojectedAnchorPos.x / unprojectedAnchorPos.w), y: Double(unprojectedAnchorPos.y / unprojectedAnchorPos.w))

        return CGPoint(x: projectedAnchorPos.x / 2.0 + 0.5, y: projectedAnchorPos.y / 2.0 + 0.5)
    }
    
    
    
    func session(_ session: ARSession, didUpdate frame: ARFrame)
    {
        var currentState = ScannerState.initializing
        if (currentCenterPoint != nil)
        {
            switch (frame.camera.trackingState)
            {
            case .normal:
                currentState = .ready
                if currentCenterPoint == nil || subjectAnchor == nil {
                    currentState = .initializing
                }
                break
            case .notAvailable:
                currentState = .notAvailable
                break
            case .limited(.excessiveMotion):
                currentState = .excessiveMotion
                break
            case .limited(.initializing), .limited(.relocalizing):
                currentState = .initializing
                break
            case .limited(.insufficientFeatures):
                currentState = .insufficientFeatures
                break
                
            default:
                // Do nothing
                break
            }
        }
        currentState = scannerStateOverride ?? currentState
        if recording {
            currentState = .ready
        }
        
        visualizer.canRecord = currentState == .ready
        if (currentState != lastScannerState)
        {
            lastScannerState = currentState
            if frame.camera.trackingState == .normal {
                if let delegate = viewDelegate {
                    DispatchQueue.main.async {
                        delegate.onScannerInitialized()
                    }
                }
            }
            
            if let delegate = viewDelegate {
                DispatchQueue.main.async {
                    switch (frame.camera.trackingState)
                    {
                    case .normal:
                        delegate.onScannerState(state: .ready)
                        break
                    case .notAvailable:
                        delegate.onScannerState(state: .notAvailable)
                        break
                    case .limited(.excessiveMotion):
                        delegate.onScannerState(state: .excessiveMotion)
                        break
                    case .limited(.initializing), .limited(.relocalizing):
                        delegate.onScannerState(state: .initializing)
                        break
                    case .limited(.insufficientFeatures):
                        delegate.onScannerState(state: .insufficientFeatures)
                        break
                        
                    default:
                        // Do nothing
                        break
                    }
                }
            }
        }
        
        if (frame.camera.trackingState == .limited(.relocalizing))
        {
            if (invalidStateStart == nil)
            {
                invalidStateStart = frame.timestamp
            }
            
            let delta = frame.timestamp - invalidStateStart!
            if (delta > 3) // reset after 3 seconds
            {
                cameraTracker.run(arConfig, options: [.resetTracking, .removeExistingAnchors, .resetSceneReconstruction, .stopTrackedRaycasts])
                invalidStateStart = nil
            }
        } else {
            invalidStateStart = nil
        }
        
        var targetPosition: SIMD3<Float>! = nil
        if (recording)
        {
            if let anchor = subjectAnchor {
                
                let viewMatrix = frame.camera.viewMatrix(for: .portrait);
                let projectionMatrix = frame.camera.projectionMatrix(for: .portrait, viewportSize: CGSize(width: 512, height: 512), zNear: 0.01, zFar: 1000);
                let viewAnchorPos = matrix_multiply(viewMatrix, matrix_multiply(anchor.transform, SIMD4<Float>(0, 0, 0, 1)))
                let unprojectedAnchorPos = matrix_multiply(projectionMatrix, viewAnchorPos);
                let projectedAnchorPos = CGPoint(x: Double(unprojectedAnchorPos.x / unprojectedAnchorPos.w), y: Double(unprojectedAnchorPos.y / unprojectedAnchorPos.w))
                
                if (abs(projectedAnchorPos.x) > 1.1 || abs(projectedAnchorPos.y) > 1.1)
                {
                    stopRecord()
                    if let delegate = viewDelegate {
                        DispatchQueue.main.async {
                            delegate.onRecordingForciblyStopped()
                        }
                    }
                }
                
                targetPosition = SIMD3<Float>(Float(projectedAnchorPos.x), Float(projectedAnchorPos.y), viewAnchorPos.z / viewAnchorPos.w);
            }
            
            if recordingStartTimestamp == nil {
                recordingStartTimestamp = frame.timestamp
            }
            let recordingDuration = frame.timestamp - recordingStartTimestamp!;
            visualizer.recordingPercentage = Float(min(recordingDuration / maxRecordDuration, 1.0))
            
            if (recordingDuration > maxRecordDuration)
            {
                if let delegate = viewDelegate {
                    DispatchQueue.main.async {
                        delegate.onRecordingForciblyStopped()
                    }
                }
                stopRecord();
                return
            }
        } else {
            visualizer.recordingPercentage = 0
            
            // Do raycast for target acquisition
            if lastRaycast == nil || frame.timestamp - lastRaycast! > raycastInterval
            {
                let centerPoint = CGPoint(x: 0, y: 0)
                lastRaycast = frame.timestamp
                
                let cameraOrigin = frame.camera.transform * SIMD4<Float>(0, 0, 0, 1)
                
                let directionCoord = SIMD4<Float>(Float(centerPoint.x), Float(centerPoint.y), Float(-1 + sqrt(centerPoint.x * centerPoint.x + centerPoint.y * centerPoint.y)), 1.0)
                let forwardPos = frame.camera.transform * directionCoord;
                let direction = forwardPos - cameraOrigin
                
                let query = ARRaycastQuery(origin: SIMD3<Float>(cameraOrigin.x, cameraOrigin.y, cameraOrigin.z), direction: SIMD3<Float>(direction.x, direction.y, direction.z), allowing: .estimatedPlane, alignment: .any)
                
                if let tracker = cameraTracker {
                    let hits = tracker.raycast(query)
                    if let target = hits.first {
                        if let prevAnchor = subjectAnchor {
                            tracker.remove(anchor: prevAnchor)
                        }
                        let anchor = ARAnchor(transform: target.worldTransform)
                        tracker.add(anchor: anchor)
                        subjectAnchor = anchor
                        let trackingPosition = matrix_multiply(anchor.transform, SIMD4<Float>(0, 0, 0, 1))
                        
                        visualizer.trackingPosition = trackingPosition
                    }
                }
            }
        }
        
        if (trackingStartTimestamp == nil)
        {
            trackingStartTimestamp = frame.timestamp
        }
        let delta = frame.timestamp - trackingStartTimestamp!
        if (!recording && delta > 120)
        {
            trackingStartTimestamp = nil
            cameraTracker.run(arConfig, options: [.removeExistingAnchors, .resetSceneReconstruction, .stopTrackedRaycasts])
        }
        
        if let depth = frame.capturedDepthData {
            recordVisionRequest = VNImageRequestHandler(cvPixelBuffer: frame.capturedImage, depthData: depth, orientation: .up, options: [.cameraIntrinsics: frame.camera.intrinsics])
        } else {
            recordVisionRequest = VNImageRequestHandler(cvPixelBuffer: frame.capturedImage, orientation: .up, options: [.cameraIntrinsics: frame.camera.intrinsics])
        }
        
        let saliencyRequest = VNGenerateObjectnessBasedSaliencyImageRequest { request, error in
            if let error = error {
                print(error.localizedDescription)
                
                return
            }
            
            if let result = (request as! VNGenerateObjectnessBasedSaliencyImageRequest).results?.first {
                self.visualizer.lastObjectSaliency = result
                
                if (self.recording)
                {
                    if let writer = self.containerWriter, let targetPosition = targetPosition {
                        writer.storeFrame(frame, saliency: result.pixelBuffer, targetPosition: targetPosition)
                    }
                }
                
                guard let salientObjects = result.salientObjects else {
                    self.visualizer.saliencyBestRect = nil
                    return
                }
                
                var bestRect: CGRect? = nil
                var bestCost: Float = 10000.0;
                var desiredIncludedCoord = CGPoint(x: 0.5, y: 0.5)
                if (self.recording)
                {
                    if let subjectAnchor = self.subjectAnchor {
                        let subjectWorldPos = matrix_multiply(subjectAnchor.transform, SIMD4<Float>(0, 0, 0, 1))
                        desiredIncludedCoord = Scanner.cameraPosition(from: subjectWorldPos, in: frame.camera)
                    }
                }
                
                let rotatedCoord = CGPoint(x: desiredIncludedCoord.y, y: 1 - desiredIncludedCoord.x)
                salientObjects.forEach {
                    if $0.bottomLeft.x > rotatedCoord.x || $0.bottomLeft.y > rotatedCoord.y || $0.topRight.x < rotatedCoord.x || $0.topRight.y < rotatedCoord.y {
                        return
                    }
                    
                    let cost: Float = Float(1.0 - $0.confidence)
                    
                    if (cost < bestCost)
                    {
                        bestRect = $0.boundingBox
                        bestCost = cost
                    }
                }
                
                self.visualizer.saliencyBestRect = bestRect
                if let rect = bestRect {
                    self.currentCenterPoint = CGPoint(x: (rect.minY + rect.maxY) / 2, y: 1 - (rect.minX + rect.maxX) / 2)
                    self.visualizer.debugPoint = self.currentCenterPoint!
                }
            }
        }
        do {
            try recordVisionRequest!.perform([saliencyRequest])
        } catch {
            print("Saliency failed")
        }
    }
    
    func onRecordingFailed() {
        containerWriter = nil
        stopRecord()
        if let delegate = viewDelegate {
            DispatchQueue.main.async {
                delegate.onRecordingStartFailed()
            }
        }
    }
    
    func session(_ session: ARSession, didFailWithError error: any Error) {
        print(error)
        stop()
        start()
    }
    
    func onAnalysisProgress(_ progress: Double) {
        if let nav = analysisDelegate {
            DispatchQueue.main.async {
                nav.setAnalysisProgress(progress * 0.9)
            }
        }
    }
    
    func onMetadataWriterProgress(_ progress: Double) {
        if let nav = analysisDelegate {
            DispatchQueue.main.async {
                nav.setAnalysisProgress(0.9 + progress * 0.1)
            }
        }
    }
    
    func onMetadataWritten(video: URL) {
        if let nav = analysisDelegate {
            DispatchQueue.main.async {
                nav.setVideoResult(video: video)
            }
        }
    }
}
