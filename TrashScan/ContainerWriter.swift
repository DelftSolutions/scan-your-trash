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
import CoreLocation

protocol ContainerWriterDelegate
{
    func onRecordingFailed()
}

class ContainerWriter : NSObject
{
    enum ContainerError: Error
    {
        case NoVideoTracksError
        case VideoOpenError
    }
    
    var uuid = UUID()
    var tempRecorder: AVAssetWriter
    var tempColorInput: AVAssetWriterInput
    var tempColorConverter: AVAssetWriterInputPixelBufferAdaptor
    var tempDepthInput: AVAssetWriterInput?
    var tempDepthConverter: AVAssetWriterInputPixelBufferAdaptor?
    var tempSaliencyInput: AVAssetWriterInput
    var tempSaliencyConverter: AVAssetWriterInputPixelBufferAdaptor
    var tempPositionInput: AVAssetWriterInput
    var tempPositionConverter: AVAssetWriterInputMetadataAdaptor
    let tempPath = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("newrecording.mov")
    var delegate: ContainerWriterDelegate?
    var depthEnabled = true
    var recordingStart: TimeInterval
    var previewURL: URL?
    
    let serialQueue = DispatchQueue(label: "TempRequestMedia")
    var lastColorFrame: CVPixelBuffer? = nil
    var lastColorFrameTime: CMTime = .zero
    
    var recycleLogo: UIImage?
    var recycleType: String?
    var streamClosed: Bool = false
    
    init(lastFrame: ARFrame, saliency: CVPixelBuffer, location: CLLocationCoordinate2D?, depthEnabled: Bool) throws
    {
        recordingStart = lastFrame.timestamp
        self.depthEnabled = depthEnabled
        
        //TODO: encode using https://en.wikipedia.org/wiki/ISO_6709
        var locationJson = "null"
        if let location = location {
            locationJson = "{\"lat\": \(location.latitude), \"lon\": \(location.longitude)}"
        }
        
        let locationAttribute = AVMutableMetadataItem()
        locationAttribute.identifier = AVMetadataIdentifier.commonIdentifierLocation
        locationAttribute.value = NSString(utf8String: locationJson)
        
        if FileManager.default.fileExists(atPath: tempPath.path) {
            try FileManager.default.removeItem(at: tempPath)
        }
        tempRecorder = try AVAssetWriter(outputURL: tempPath, fileType: .mov)
        tempRecorder.shouldOptimizeForNetworkUse = false
        tempRecorder.overallDurationHint = CMTime(value: 10, timescale: 600)
        tempRecorder.metadata.append(locationAttribute)
        
        let codec = AVVideoCodecType.proRes422LT

        tempColorInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: 3840,
            AVVideoHeightKey: 2160,
        ])
        tempColorInput.expectsMediaDataInRealTime = true
        tempColorInput.transform = CGAffineTransform(rotationAngle: CGFloat.pi / 2)
        
        let colorPixelBufferAttributes: [String: Any] = [
            String(kCVPixelBufferIOSurfacePropertiesKey): [:],
            String(kCVPixelBufferMetalCompatibilityKey): false,
            String(kCVPixelBufferPixelFormatTypeKey): CVPixelBufferGetPixelFormatType(lastFrame.capturedImage),
            String(kCVPixelBufferWidthKey): CVPixelBufferGetWidth(lastFrame.capturedImage),
            String(kCVPixelBufferHeightKey): CVPixelBufferGetHeight(lastFrame.capturedImage)
        ]
        tempColorConverter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: tempColorInput, sourcePixelBufferAttributes: colorPixelBufferAttributes)
        
        if depthEnabled {
            tempDepthInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.hevc,
                AVVideoWidthKey: CVPixelBufferGetWidth(lastFrame.sceneDepth!.depthMap),
                AVVideoHeightKey: CVPixelBufferGetHeight(lastFrame.sceneDepth!.depthMap),
                AVVideoCompressionPropertiesKey: [
                    AVVideoMaxKeyFrameIntervalKey: 1,
                    AVVideoAverageBitRateKey: 1000000,
                    
                ],
            ])
            tempDepthInput!.expectsMediaDataInRealTime = true
            tempDepthInput!.transform = CGAffineTransform(rotationAngle: CGFloat.pi / 2)
            let depthPixelBufferAttributes: [String: Any] = [
                String(kCVPixelBufferIOSurfacePropertiesKey): [:],
                String(kCVPixelBufferPixelFormatTypeKey): kCVPixelFormatType_24RGB,
                String(kCVPixelBufferWidthKey): CVPixelBufferGetWidth(lastFrame.sceneDepth!.depthMap),
                String(kCVPixelBufferHeightKey): CVPixelBufferGetHeight(lastFrame.sceneDepth!.depthMap)
            ]
            tempDepthConverter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: tempDepthInput!, sourcePixelBufferAttributes: depthPixelBufferAttributes)
        }
        tempSaliencyInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: CVPixelBufferGetWidth(saliency),
            AVVideoHeightKey: CVPixelBufferGetHeight(saliency),
            AVVideoCompressionPropertiesKey: [
                AVVideoMaxKeyFrameIntervalKey: 1,
                AVVideoAverageBitRateKey: 1000000,
                
            ],
        ])
        tempSaliencyInput.expectsMediaDataInRealTime = true
        tempSaliencyInput.transform = CGAffineTransform(rotationAngle: CGFloat.pi / 2)
        let saliencyPixelBufferAttributes: [String: Any] = [
            String(kCVPixelBufferIOSurfacePropertiesKey): [:],
            String(kCVPixelBufferPixelFormatTypeKey): kCVPixelFormatType_24RGB,
            String(kCVPixelBufferWidthKey): CVPixelBufferGetWidth(saliency),
            String(kCVPixelBufferHeightKey): CVPixelBufferGetHeight(saliency),
        ]
        tempSaliencyConverter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: tempSaliencyInput, sourcePixelBufferAttributes: saliencyPixelBufferAttributes)
        
        let positionSpec: NSDictionary = [
                    kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
                    "mdta/nl.delftsolutions.trashScan.targetPosition",
                    kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
                    kCMMetadataBaseDataType_JSON
        ]
        var formatDescription: CMMetadataFormatDescription?
        let generatedDescriptionResult = CMMetadataFormatDescriptionCreateWithMetadataSpecifications(
            allocator: nil,
            metadataType: kCMMetadataFormatType_Boxed,
            metadataSpecifications: [positionSpec] as CFArray,
            formatDescriptionOut: &formatDescription
        )
        guard generatedDescriptionResult == 0 else {
            print("Error during metadata registration: \(generatedDescriptionResult)")
            throw NSError(domain: "", code: 0, userInfo: nil)
        }
        
        tempPositionInput = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: formatDescription!)
        tempPositionInput.expectsMediaDataInRealTime = true
        tempPositionConverter = AVAssetWriterInputMetadataAdaptor(assetWriterInput: tempPositionInput)
        
        super.init()
        
        tempRecorder.add(tempColorInput)
        if let depthInput = tempDepthInput {
            tempRecorder.add(depthInput)
        }
        tempRecorder.add(tempSaliencyInput)
        tempRecorder.add(tempPositionInput)
        
        if !tempRecorder.startWriting() {
            print(tempRecorder.error!)
            throw tempRecorder.error!
        }
        
        tempRecorder.startSession(atSourceTime: .zero)
    }
    
    func stopRecording() async
    {
        streamClosed = true
        await tempRecorder.finishWriting()
        previewURL = tempRecorder.outputURL
    }
    
    func storeFrame(_ frame: ARFrame, saliency: CVPixelBuffer, targetPosition: SIMD3<Float>)
    {
        serialQueue.async { [self] in
            let context = CIContext()
            if tempRecorder.status == .failed {
                if let delegate = delegate {
                    print(tempRecorder.error)
                    delegate.onRecordingFailed()
                }
                return;
            }
            
            if (streamClosed)
            {
                return
            }
            
            let time = CMTime(seconds: Double(frame.timestamp - recordingStart), preferredTimescale: 600)
            
            if tempColorInput.isReadyForMoreMediaData {
                tempColorConverter.append(frame.capturedImage, withPresentationTime: time)
            } else {
                lastColorFrame = frame.capturedImage
                lastColorFrameTime = time
                print("Color converter not ready")
            }
            
            if self.depthEnabled {
                if tempDepthInput!.isReadyForMoreMediaData {
                    if tempDepthConverter!.pixelBufferPool != nil {
                        var depthPixelBuffer: CVPixelBuffer?
                        if CVPixelBufferPoolCreatePixelBuffer(nil, tempDepthConverter!.pixelBufferPool!, &depthPixelBuffer) == kCVReturnSuccess {
                            let depthImage = CIImage(cvPixelBuffer: frame.sceneDepth!.depthMap)
                            context.render(depthImage, to: depthPixelBuffer!)
                            
                            tempDepthConverter!.append(depthPixelBuffer!, withPresentationTime: time)
                        } else {
                            print("Depth pixel buffer alloc failed")
                        }
                        
                    } else {
                        print("No depth pixel buffer pool")
                    }
                } else {
                    print("Depth converter not ready")
                }
            }
            if tempSaliencyInput.isReadyForMoreMediaData {
                if tempSaliencyConverter.pixelBufferPool != nil {
                    var saliencyPixelBuffer: CVPixelBuffer?
                    if CVPixelBufferPoolCreatePixelBuffer(nil, tempSaliencyConverter.pixelBufferPool!, &saliencyPixelBuffer) == kCVReturnSuccess {
                        let saliencyImage = CIImage(cvPixelBuffer: saliency)
                        context.render(saliencyImage, to: saliencyPixelBuffer!)

                        tempSaliencyConverter.append(saliencyPixelBuffer!, withPresentationTime: time)
                    } else {
                        print("Saliency pixel buffer alloc failed")
                    }
                
                } else {
                    print("No saliency pixel buffer pool")
                }
            } else {
                print("Saliency converter not ready")
            }
    
            if tempPositionInput.isReadyForMoreMediaData {
                let positionMetadata = AVMutableMetadataItem()
                positionMetadata.value = [
                    "x": targetPosition.x,
                    "y": targetPosition.y,
                    "z": targetPosition.z
                ] as NSDictionary
                positionMetadata.dataType = String(kCMMetadataBaseDataType_JSON)
                positionMetadata.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.targetPosition", keySpace: .quickTimeMetadata)
                
                tempPositionConverter.append(AVTimedMetadataGroup(items: [
                    positionMetadata,
                ], timeRange: CMTimeRange(start: time, duration: .invalid)))
            } else {
                print("Position converter not ready")
            }
            
        }
    }
    
    func setMetadata(recycleType: String, recycleLogo: UIImage?)
    {
        self.recycleLogo = recycleLogo
        self.recycleType = recycleType
    }
    
    func analyzeRecordedData() -> Task<[Any], any Error>
    {
        return Task(priority: .background) { () -> [Any] in
            let asset = AVURLAsset(url: previewURL!)
            
            let reader = try! AVAssetReader(asset: asset)
            
            let tracks = try? await reader.asset.loadTracks(withMediaType: .video);
        
            guard let tracks = tracks else {
                throw ContainerError.NoVideoTracksError
                
            }
            
            if tracks.count == 0 {
                throw ContainerError.NoVideoTracksError
            }
            
            let colorTrack = tracks[0]
            let output = AVAssetReaderTrackOutput(track: colorTrack, outputSettings: [String(kCVPixelBufferPixelFormatTypeKey): kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange])
            
            reader.add(output)
            
            if !reader.startReading() {
                throw ContainerError.VideoOpenError
            }
            
            guard let buffer = output.copyNextSampleBuffer() else {
                throw ContainerError.VideoOpenError
            }
            
            let imageBuffer = CMSampleBufferGetImageBuffer(buffer);
            print(imageBuffer)
            
            return [1]
        }
    }
}
