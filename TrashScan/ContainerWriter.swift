//
//  ContainerWriter.swift
//  TrashScan
//
//  Created by Max Maton on 20/05/2025.
//

import Foundation
import AVFoundation
import ARKit
import Accelerate

protocol ContainerWriterDelegate
{
}

class ContainerWriter
{
    var uuid = UUID()
    var tempRecorder: AVAssetWriter
    var tempColorInput: AVAssetWriterInput
    var tempColorConverter: AVAssetWriterInputPixelBufferAdaptor
    var tempDepthInput: AVAssetWriterInput
    var tempDepthConverter: AVAssetWriterInputPixelBufferAdaptor
    let tempPath = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("newrecording.mov")
    var delegate: ContainerWriterDelegate?
    var recordingStart: TimeInterval
    var lastFrame: CMTime!
    
    init(lastFrame: ARFrame) throws
    {
        recordingStart = lastFrame.timestamp
        
        if FileManager.default.fileExists(atPath: tempPath.path) {
            try FileManager.default.removeItem(at: tempPath)
        }
        tempRecorder = try AVAssetWriter(outputURL: tempPath, fileType: .mov)
        tempRecorder.shouldOptimizeForNetworkUse = false
        tempRecorder.overallDurationHint = CMTime(value: 10, timescale: 600)
        
        let codec = AVVideoCodecType.proRes422LT

        tempColorInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: 3840,
            AVVideoHeightKey: 2160,
        ])
        
        let colorPixelBufferAttributes: [String: Any] = [
            String(kCVPixelBufferIOSurfacePropertiesKey): [:],
            String(kCVPixelBufferMetalCompatibilityKey): false,
            String(kCVPixelBufferPixelFormatTypeKey): CVPixelBufferGetPixelFormatType(lastFrame.capturedImage),
            String(kCVPixelBufferWidthKey): CVPixelBufferGetWidth(lastFrame.capturedImage),
            String(kCVPixelBufferHeightKey): CVPixelBufferGetHeight(lastFrame.capturedImage)
        ]
        tempColorConverter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: tempColorInput, sourcePixelBufferAttributes: colorPixelBufferAttributes)
        
        tempDepthInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: CVPixelBufferGetWidth(lastFrame.sceneDepth!.depthMap),
            AVVideoHeightKey: CVPixelBufferGetHeight(lastFrame.sceneDepth!.depthMap),
            AVVideoCompressionPropertiesKey: [
                AVVideoMaxKeyFrameIntervalKey: 1,
                AVVideoAverageBitRateKey: 1000000,
                
            ],
        ])
        print(CVPixelBufferGetPixelFormatType(lastFrame.sceneDepth!.depthMap))
        let depthPixelBufferAttributes: [String: Any] = [
            String(kCVPixelBufferIOSurfacePropertiesKey): [:],
            String(kCVPixelBufferMetalCompatibilityKey): false,
            String(kCVPixelBufferPixelFormatTypeKey): kCVPixelFormatType_24RGB,
            String(kCVPixelBufferWidthKey): CVPixelBufferGetWidth(lastFrame.sceneDepth!.depthMap),
            String(kCVPixelBufferHeightKey): CVPixelBufferGetHeight(lastFrame.sceneDepth!.depthMap)
        ]
        tempDepthConverter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: tempDepthInput, sourcePixelBufferAttributes: depthPixelBufferAttributes)
        
        tempRecorder.add(tempColorInput)
        tempRecorder.add(tempDepthInput)
        
        if !tempRecorder.startWriting() {
            print(tempRecorder.error)
            throw tempRecorder.error!
        }
        
        tempRecorder.startSession(atSourceTime: CMTime(seconds: 0, preferredTimescale: 600))
    }
    
    func stopRecording() async
    {
        tempRecorder.endSession(atSourceTime: lastFrame!)
        await tempRecorder.finishWriting()
        
        let rootViewController = UIApplication.shared.windows.first?.rootViewController
        
        let activityViewController = await UIActivityViewController(activityItems: [tempPath], applicationActivities: nil)
        
        await rootViewController!.present(activityViewController, animated: true, completion: nil)
    }
    
    func storeFrame(_ frame: ARFrame)
    {
        print(tempRecorder.status.rawValue)
        if tempRecorder.status == .failed {
            print(tempRecorder.error)
            return;
        }
        guard let depth = frame.sceneDepth else {
            print("nodepth")
            return
        }
        
        let time = CMTime(seconds: Double(frame.timestamp - recordingStart), preferredTimescale: 600)
        lastFrame = time
        
        tempColorConverter.append(frame.capturedImage, withPresentationTime: time)
        //tempColorInput.markAsFinished()
        
        guard let pool = tempDepthConverter.pixelBufferPool else {
            print("nopool")
            return
        }
        
        var pixelBuffer: CVPixelBuffer?
        let status = CVPixelBufferPoolCreatePixelBuffer(nil, tempDepthConverter.pixelBufferPool!, &pixelBuffer)
        if status != kCVReturnSuccess {
            //tempDepthInput.markAsFinished()
            return;
        }
        
        let depthImage = CIImage(cvPixelBuffer: depth.depthMap)
        let context = CIContext()
        context.render(depthImage, to: pixelBuffer!)
        
        tempDepthConverter.append(pixelBuffer!, withPresentationTime: time)
        //tempDepthInput.markAsFinished()
    }
}
