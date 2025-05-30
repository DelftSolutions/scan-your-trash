//
//  Scanner.swift
//  TrashScan
//
//  Created by Max Maton on 20/05/2025.
//

import AVKit
import ARKit
import VisionKit

enum ScannerError : Error
{
    case runtimeError(String)
}

protocol ScannerDelegate : AnyObject
{
    func onTrackingStateChanged(state: ARCamera.TrackingState);
    
    func onRecordingStartFailed();
    func onRecordingForciblyStopped();
}

class Scanner : NSObject, ARSessionDelegate, ContainerWriterDelegate
{
    let maxRecordDuration: TimeInterval = 10
    
    let cameraTracker = ARSession()
    let arConfig = ARWorldTrackingConfiguration()
    let visualizer = ScannerVisualizer()
    var recording = false;
    var subjectAnchor: ARAnchor? = nil
    var delegate: ScannerDelegate? = nil
    var lastCameraState: ARCamera.TrackingState = .notAvailable
    var recordVisionRequest: VNImageRequestHandler? = nil
    var trackingStartTimestamp: TimeInterval? = nil
    var recordingStartTimestamp: TimeInterval? = nil
    var invalidStateStart: TimeInterval? = nil
    var currentCenterPoint: CGPoint? = nil
    var barcodeDetectionInFlight = false
    var containerWriter: ContainerWriter? = nil
    
    override init() {
        super.init()
        
        visualizer.session = cameraTracker
        
        if #available(iOS 16.0, *) {
            if let hiResFormat = ARWorldTrackingConfiguration.recommendedVideoFormatFor4KResolution
            {
                arConfig.videoFormat = hiResFormat
            }
            arConfig.videoHDRAllowed = true
        }
        arConfig.frameSemantics.insert(.sceneDepth)
        arConfig.isAutoFocusEnabled = true
        arConfig.worldAlignment = .gravityAndHeading
        arConfig.sceneReconstruction = .mesh
        arConfig.planeDetection = [.horizontal, .vertical]
        
        cameraTracker.delegate = self
    }
    
    func start() {
        cameraTracker.run(arConfig, options: [.resetTracking, .removeExistingAnchors, .resetSceneReconstruction, .stopTrackedRaycasts])
    }
    
    func stop()
    {
        cameraTracker.pause()
    }
    
    func startRecord()
    {
        guard let center = currentCenterPoint else
        {
            return;
        }
        startRecordingAt(screenPos: CGPoint(x: center.x * 2 - 1, y: center.y * 2 - 1))
    }
        
    func startRecordingAt(screenPos: CGPoint)
    {
        let cameraOrigin = cameraTracker.currentFrame!.camera.transform * SIMD4<Float>(0, 0, 0, 1)
        
        let directionCoord = SIMD4<Float>(Float(screenPos.x), Float(screenPos.y), Float(-1 + sqrt(screenPos.x * screenPos.x + screenPos.y * screenPos.y)), 1.0)
        let forwardPos = cameraTracker.currentFrame!.camera.transform * directionCoord;
        let direction = forwardPos - cameraOrigin
        
        let query = ARRaycastQuery(origin: SIMD3<Float>(cameraOrigin.x, cameraOrigin.y, cameraOrigin.z), direction: SIMD3<Float>(direction.x, direction.y, direction.z), allowing: .estimatedPlane, alignment: .any)
        
        let hits = cameraTracker.raycast(query)
        
        if let target = hits.first {
            recording = true
            visualizer.isRecording = true
            recordingStartTimestamp = cameraTracker.currentFrame!.timestamp
            
            let anchor = ARAnchor(transform: target.worldTransform)
            cameraTracker.add(anchor: anchor)
            subjectAnchor = anchor
            visualizer.trackingAnchor = anchor
            containerWriter = try? ContainerWriter(lastFrame: cameraTracker.currentFrame!, saliency: visualizer.lastObjectSaliency!.pixelBuffer, location: CLLocationManager().location?.coordinate)
            if containerWriter == nil
            {
                if let delegate = delegate {
                    delegate.onRecordingForciblyStopped()
                }
                stopRecord();
            }
            containerWriter!.delegate = self
        } else {
            if let delegate = delegate {
                delegate.onRecordingStartFailed()
            }
        }
    }
    
    func stopRecord()
    {
        recording = false
        subjectAnchor = nil
        currentCenterPoint = nil
        visualizer.trackingAnchor = nil
        visualizer.lastObjectSaliency = nil
        recordingStartTimestamp = nil
        visualizer.isRecording = false
        cameraTracker.run(arConfig, options: [.resetTracking, .removeExistingAnchors, .resetSceneReconstruction, .stopTrackedRaycasts])
        if let container = containerWriter {
            Task {
                await container.stopRecording()
            }
        }
    }
    
    func session(_ session: ARSession, didUpdate frame: ARFrame)
    {
        if (frame.camera.trackingState != lastCameraState)
        {
            lastCameraState = frame.camera.trackingState
            if (delegate != nil)
            {
                delegate!.onTrackingStateChanged(state: frame.camera.trackingState)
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
                    if let delegate = delegate {
                        delegate.onRecordingForciblyStopped()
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
                if let delegate = delegate {
                    delegate.onRecordingForciblyStopped()
                }
                stopRecord();
                return
            }
        } else {
            visualizer.recordingPercentage = 0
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
        
        recordVisionRequest = VNImageRequestHandler(cvPixelBuffer: cameraTracker.currentFrame!.capturedImage, orientation: .up, options: [.cameraIntrinsics: cameraTracker.currentFrame!.camera.intrinsics])
        
        let saliencyRequest = VNGenerateObjectnessBasedSaliencyImageRequest { request, error in
            if let error = error {
                print(error.localizedDescription)
                
                return
            }
            
            if let result = (request as! VNGenerateObjectnessBasedSaliencyImageRequest).results?.first {
                self.visualizer.lastObjectSaliency = result
                
                if (self.recording)
                {
                    if let writer = self.containerWriter {
                        writer.storeFrame(frame, saliency: result.pixelBuffer, targetPosition: targetPosition!)
                    }
                }
                
                guard let salientObjects = result.salientObjects else {
                    self.visualizer.saliencyBestRect = nil
                    return
                }
                
                var bestRect: CGRect? = nil
                var bestDistance = 10000.0;
                self.currentCenterPoint = nil
                salientObjects.forEach {
                    let imageSpaceCenter = CGPoint(x: ($0.bottomLeft.x + $0.bottomRight.x) / 2, y: ($0.topLeft.y + $0.bottomLeft.y) / 2)
                    let cameraSpaceCenter = CGPoint(x: imageSpaceCenter.x * 2 - 1.0, y: imageSpaceCenter.y * 2 - 1.0)
                    
                    let centerDistance = sqrt(cameraSpaceCenter.x * cameraSpaceCenter.x + cameraSpaceCenter.y * cameraSpaceCenter.y) / Double($0.confidence)
                    
                    if (centerDistance < bestDistance)
                    {
                        bestRect = $0.boundingBox
                        bestDistance = centerDistance
                    }
                }
                
                self.visualizer.saliencyBestRect = bestRect
                if let rect = bestRect {
                    self.currentCenterPoint = CGPoint(x: (rect.minX + rect.maxX) / 2, y: (rect.minY + rect.maxY) / 2)
                }
            }
        }
        do {
            try recordVisionRequest!.perform([saliencyRequest])
        } catch {
            print("Saliency failed")
        }
        
        //print("frame \(frame.timestamp) \(frame.worldMappingStatus) \(frame.camera.trackingState)")
    }
    
    func onRecordingFailed() {
        containerWriter = nil
        stopRecord()
        if let delegate = delegate {
            delegate.onRecordingStartFailed()
        }
    }
    
    func session(_ session: ARSession, didFailWithError error: any Error) {
        print(error)
        start()
    }
}
