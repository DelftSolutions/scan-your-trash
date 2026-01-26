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
import Sentry

protocol ContainerWriterDelegate
{
    func onRecordingFailed()
}

protocol AnalysisProgressDelegate
{
    func onAnalysisProgress(_ progress: Double)
}

protocol MetadataWriterProgressDelegate
{
    func onMetadataWriterProgress(_ progress: Double)
    func onMetadataWritten(video: URL)
}

class ContainerWriter : NSObject
{
    enum ContainerError: Error
    {
        case NoVideoTracksError
        case VideoOpenError
        case ReadFailedError
    }
    
    class AnalysisSample : CustomStringConvertible
    {
        var timeStamp: CMTime = CMTime()
        var barcodes: [VNBarcodeObservation] = []
        var textElements: [VNRecognizedText] = []
        var classification: VNClassificationObservation = VNClassificationObservation()
        
        var description: String
        {
            return "\(timeStamp)\nbarcodes: \(barcodes.count)\ntext: \(textElements)\nclassification: \(classification.identifier)"
        }
    }
    
    static func matrix4x4toDict(_ m: simd_float4x4) -> NSDictionary
    {
        [
            "matrix4x4": [
                [m.columns.0.x, m.columns.1.x, m.columns.2.x, m.columns.3.x] as NSArray,
                [m.columns.0.y, m.columns.1.y, m.columns.2.y, m.columns.3.y] as NSArray,
                [m.columns.0.z, m.columns.1.z, m.columns.2.z, m.columns.3.z] as NSArray,
                [m.columns.0.w, m.columns.1.w, m.columns.2.w, m.columns.3.w] as NSArray,
            ] as NSArray
        ] as NSDictionary
    }
    static func matrix4x4toJson(_ m: simd_float4x4, json: JSONEncoder) -> NSString
    {
        let data = try! json.encode([
            "matrix4x4": [
                [m.columns.0.x, m.columns.1.x, m.columns.2.x, m.columns.3.x],
                [m.columns.0.y, m.columns.1.y, m.columns.2.y, m.columns.3.y],
                [m.columns.0.z, m.columns.1.z, m.columns.2.z, m.columns.3.z],
                [m.columns.0.w, m.columns.1.w, m.columns.2.w, m.columns.3.w],
            ]
        ])
        return NSString(data: data, encoding: NSUTF8StringEncoding)!
    }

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
    let resultPath = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("result.mov")
    var delegate: ContainerWriterDelegate?
    var depthEnabled = true
    var recordingStart: TimeInterval
    var lastFrameTime: CMTime?
    var previewURL: URL?
    
    let serialQueue = DispatchQueue(label: "ContainerWriter")
    var lastColorFrame: CVPixelBuffer? = nil
    var lastColorFrameTime: CMTime = .zero
    
    var recycleLogo: UIImage?
    var recycleType: String?
    var streamClosed: Bool = false
    var isStopping: Bool = false
    
    init(lastFrame: ARFrame, saliency: CVPixelBuffer, location: CLLocationCoordinate2D?, depthEnabled: Bool, targetWorldPosition: SIMD3<Float>) throws
    {
        recordingStart = lastFrame.timestamp
        self.depthEnabled = depthEnabled
        
        if FileManager.default.fileExists(atPath: tempPath.path) {
            try! FileManager.default.removeItem(at: tempPath)
        }
        tempRecorder = try! AVAssetWriter(outputURL: tempPath, fileType: .mov)
        tempRecorder.shouldOptimizeForNetworkUse = false
        tempRecorder.overallDurationHint = CMTime(value: 10, timescale: 600)
        
        let proresSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.proRes422LT,
            AVVideoWidthKey: lastFrame.camera.imageResolution.width,
            AVVideoHeightKey: lastFrame.camera.imageResolution.height,
        ]
        
        var forceHevc = false
        if lastFrame.camera.imageResolution.width < 3840 || lastFrame.camera.imageResolution.height < 2160 {
            forceHevc = true
        }
        
        if !forceHevc && tempRecorder.canApply(outputSettings: proresSettings, forMediaType: .video)
        {
            tempColorInput = AVAssetWriterInput(mediaType: .video, outputSettings: proresSettings)
        } else {
            let hevcSettings: [String: Any] = [
                AVVideoCodecKey: AVVideoCodecType.jpeg,
                AVVideoCompressionPropertiesKey: [
                    AVVideoAverageBitRateKey: 8*512*1024*1024 / 10, // 512mb target with max recording of 10 seconds
                    AVVideoMaxKeyFrameIntervalKey: 1,
                ],
                AVVideoWidthKey: lastFrame.camera.imageResolution.width,
                AVVideoHeightKey: lastFrame.camera.imageResolution.height,
            ]
            tempColorInput = AVAssetWriterInput(mediaType: .video, outputSettings: hevcSettings)
        }

        tempColorInput.expectsMediaDataInRealTime = true
        tempColorInput.transform = CGAffineTransform(rotationAngle: CGFloat.pi / 2)

        if let location = location {
            // https://en.wikipedia.org/wiki/ISO_6709
            // Truncated precision to indicate rough accuracy
            let latRepr = location.latitude.formatted(
                .number
                    .precision(.integerAndFractionLength(integer: 2, fraction: 2))
                    .locale(Locale(identifier: "en_US"))
                    .sign(strategy: .always())
            )
            let lngRepr = location.longitude.formatted(
                .number
                    .precision(.integerAndFractionLength(integer: 3, fraction: 2))
                    .locale(Locale(identifier: "en_US"))
                    .sign(strategy: .always())
            )
            let isoRepr = "\(latRepr)\(lngRepr)/"
            
            let locationAttribute = AVMutableMetadataItem()
            locationAttribute.identifier = AVMetadataIdentifier.commonIdentifierLocation
            locationAttribute.dataType = kCMMetadataDataType_QuickTimeMetadataLocation_ISO6709 as String
            locationAttribute.value = NSString(utf8String: isoRepr)
            
            tempRecorder.metadata.append(locationAttribute)
        }
        
        // These metadata items should actually have dataType = kCMMetadataBaseDataType_JSON
        // Unfortunately python LibAV doesn't support json metadata items
        let json = JSONEncoder()
        json.outputFormatting = []
        
        let targetWorldPosAttribute = AVMutableMetadataItem()
        targetWorldPosAttribute.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.targetPosition.world_space", keySpace: .quickTimeMetadata)
        targetWorldPosAttribute.dataType = String(kCMMetadataBaseDataType_UTF8)
        targetWorldPosAttribute.value = try! json.encode([
            "x": targetWorldPosition.x,
            "y": targetWorldPosition.y,
            "z": targetWorldPosition.z
        ]) as NSData
        tempRecorder.metadata.append(targetWorldPosAttribute)
        
        let cameraProjectionMatrixAttribute = AVMutableMetadataItem()
        cameraProjectionMatrixAttribute.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.projection_matrix", keySpace: .quickTimeMetadata)
        cameraProjectionMatrixAttribute.dataType = String(kCMMetadataBaseDataType_UTF8)
        
        cameraProjectionMatrixAttribute.value = ContainerWriter.matrix4x4toJson(lastFrame.camera.projectionMatrix, json: json)
        tempRecorder.metadata.append(cameraProjectionMatrixAttribute)
        
        let cameraIntrinsicsAttribute = AVMutableMetadataItem()
        cameraIntrinsicsAttribute.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.intrinsics", keySpace: .quickTimeMetadata)
        cameraIntrinsicsAttribute.dataType = String(kCMMetadataBaseDataType_UTF8)
        let i = lastFrame.camera.intrinsics
        cameraIntrinsicsAttribute.value = try! json.encode([
            "matrix3x3": [
                [i.columns.0.x, i.columns.1.x, i.columns.2.x],
                [i.columns.0.y, i.columns.1.y, i.columns.2.y],
                [i.columns.0.z, i.columns.1.z, i.columns.2.z],
            ]
        ]) as NSData
        tempRecorder.metadata.append(cameraIntrinsicsAttribute)
        
        let creationTimeAttribute = AVMutableMetadataItem()
        creationTimeAttribute.identifier = AVMetadataIdentifier.commonIdentifierCreationDate
        creationTimeAttribute.value = Date() as NSDate
        tempRecorder.metadata.append(creationTimeAttribute)
        
        if let lensData = lastFrame.exifData["LensSpecification"] as? [NSNumber] {
            let lensSpecificationAttribute = AVMutableMetadataItem()
            lensSpecificationAttribute.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.lens_specification", keySpace: .quickTimeMetadata)
            lensSpecificationAttribute.dataType = String(kCMMetadataBaseDataType_UTF8)
            let mapped = lensData.map { $0.floatValue }
            lensSpecificationAttribute.value = try! json.encode(mapped) as NSData
            tempRecorder.metadata.append(lensSpecificationAttribute)
        }
        
        if let lensModel = lastFrame.exifData["LensModel"] as? NSString
        {
            let lensModelAttribute = AVMutableMetadataItem()
            lensModelAttribute.identifier = AVMetadataItem.identifier(forKey: "com.apple.quicktime.camera.lens_model", keySpace: .quickTimeMetadata)
            lensModelAttribute.dataType = String(kCMMetadataBaseDataType_UTF8)
            lensModelAttribute.value = lensModel
            tempColorInput.metadata.append(lensModelAttribute)
        }
        
        if let lensMake = lastFrame.exifData["LensMake"] as? NSString
        {
            let makeAttribute = AVMutableMetadataItem()
            makeAttribute.identifier = AVMetadataItem.identifier(forKey: "com.apple.quicktime.make", keySpace: .quickTimeMetadata)
            makeAttribute.dataType = String(kCMMetadataBaseDataType_UTF8)
            makeAttribute.value = lensMake
            tempColorInput.metadata.append(makeAttribute)
        }
        
        if let lensModel = lastFrame.exifData["LensModel"] as? NSString
        {
            let modelAttribute = AVMutableMetadataItem()
            modelAttribute.identifier = AVMetadataItem.identifier(forKey: "com.apple.quicktime.model", keySpace: .quickTimeMetadata)
            modelAttribute.dataType = String(kCMMetadataBaseDataType_UTF8)
            let lensInfo = lensModel
            modelAttribute.value = (lensInfo.components(separatedBy: " back").first ?? UIDevice.current.model) as NSString
            tempColorInput.metadata.append(modelAttribute)
        }
        
        if let focalLength = lastFrame.exifData["FocalLenIn35mmFilm"] as? NSNumber
        {
            let focalLength35EquivAttribute = AVMutableMetadataItem()
            focalLength35EquivAttribute.identifier = AVMetadataItem.identifier(forKey: "com.apple.quicktime.camera.focal_length.35mm_equivalent", keySpace: .quickTimeMetadata)
            focalLength35EquivAttribute.dataType = String(kCMMetadataBaseDataType_Float32)
            focalLength35EquivAttribute.value = focalLength
            tempColorInput.metadata.append(focalLength35EquivAttribute)
        }
        
        let colorPixelBufferAttributes: [String: Any] = [
            String(kCVPixelBufferIOSurfacePropertiesKey): [:],
            String(kCVPixelBufferMetalCompatibilityKey): false,
            String(kCVPixelBufferPixelFormatTypeKey): CVPixelBufferGetPixelFormatType(lastFrame.capturedImage),
            String(kCVPixelBufferWidthKey): CVPixelBufferGetWidth(lastFrame.capturedImage),
            String(kCVPixelBufferHeightKey): CVPixelBufferGetHeight(lastFrame.capturedImage)
        ]
        tempColorConverter = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: tempColorInput, sourcePixelBufferAttributes: colorPixelBufferAttributes)
        
        let hevcSupported = AVAssetExportSession.allExportPresets().contains(AVAssetExportPresetHEVCHighestQuality)

        if depthEnabled {
            tempDepthInput = AVAssetWriterInput(mediaType: .video, outputSettings: [
                AVVideoCodecKey: hevcSupported ? AVVideoCodecType.hevc : .h264,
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
            AVVideoCodecKey: hevcSupported ? AVVideoCodecType.hevc : .h264,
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
                    "mdta/nl.delftsolutions.trashScan.targetPosition.camera_space",
                    kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
                    kCMMetadataBaseDataType_JSON
        ]
        let cameraRotationSpec: NSDictionary = [
                    kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
                    "mdta/nl.delftsolutions.trashScan.camera.euler_rotation",
                    kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
                    kCMMetadataBaseDataType_JSON
        ]
        let cameraPositionSpec: NSDictionary = [
                    kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
                    "mdta/nl.delftsolutions.trashScan.camera.position",
                    kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
                    kCMMetadataBaseDataType_JSON
        ]
        let exposureBiasSpec: NSDictionary = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
            "mdta/nl.delftsolutions.trashScan.camera.exposure_bias",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
            kCMMetadataBaseDataType_Float32
        ]
        let focalLengthSpec: NSDictionary = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
            "mdta/nl.delftsolutions.trashScan.camera.focal_length",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
            kCMMetadataBaseDataType_Float32
        ]
        let exposureTimeSpec: NSDictionary = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
            "mdta/nl.delftsolutions.trashScan.camera.exposure_time",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
            kCMMetadataBaseDataType_Float32
        ]
        let apertureValueSpec: NSDictionary = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
            "mdta/nl.delftsolutions.trashScan.camera.aperture_value",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
            kCMMetadataBaseDataType_Float32
        ]
        let whiteBalanceSpec: NSDictionary = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
            "mdta/nl.delftsolutions.trashScan.camera.white_balance",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
            kCMMetadataBaseDataType_Float32
        ]
        let shutterSpeedValueSpec: NSDictionary = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
            "mdta/nl.delftsolutions.trashScan.camera.shutter_speed",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
            kCMMetadataBaseDataType_Float32
        ]
        let brightnessValueSpec: NSDictionary = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
            "mdta/nl.delftsolutions.trashScan.camera.brightness",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
            kCMMetadataBaseDataType_Float32
        ]
        let viewMatrixSpec: NSDictionary = [
            kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
            "mdta/nl.delftsolutions.trashScan.camera.view_matrix",
            kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
            kCMMetadataBaseDataType_JSON
        ]

        var formatDescription: CMMetadataFormatDescription?
        let generatedDescriptionResult = CMMetadataFormatDescriptionCreateWithMetadataSpecifications(
            allocator: nil,
            metadataType: kCMMetadataFormatType_Boxed,
            metadataSpecifications: [
                positionSpec,
                cameraPositionSpec,
                cameraRotationSpec,
                exposureBiasSpec,
                focalLengthSpec,
                exposureTimeSpec,
                apertureValueSpec,
                whiteBalanceSpec,
                shutterSpeedValueSpec,
                brightnessValueSpec,
                viewMatrixSpec,
            ] as CFArray,
            formatDescriptionOut: &formatDescription
        )
        guard generatedDescriptionResult == 0 else {
            print("Error during metadata registration: \(generatedDescriptionResult)")
            throw NSError(domain: "", code: Int(generatedDescriptionResult), userInfo: nil)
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
            Sentry.SentrySDK.capture(error: tempRecorder.error!)
            throw tempRecorder.error!
        }
        
        tempRecorder.startSession(atSourceTime: .zero)
    }
    
    func stopRecording(callback: @escaping (_ url: URL) -> Void)
    {
        guard !isStopping else
        {
            print("duplicate stop")
            return
        }
        isStopping = true

        serialQueue.async {
            self.streamClosed = true
            self.tempColorInput.markAsFinished()
            self.tempDepthInput?.markAsFinished()
            self.tempSaliencyInput.markAsFinished()
            self.tempPositionInput.markAsFinished()
            
            guard let lastFrameTime = self.lastFrameTime else {
                self.tempRecorder.cancelWriting()
                if let delegate = self.delegate {
                    delegate.onRecordingFailed()
                }
                return
            }
            
            self.tempRecorder.endSession(atSourceTime: CMTime(value: lastFrameTime.value + 1, timescale: 600))

            Task {
                await self.tempRecorder.finishWriting()
                self.previewURL = self.tempRecorder.outputURL
                
                callback(self.tempRecorder.outputURL)
                
                return 0
            }
        }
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
            
            if (streamClosed) { return }
            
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
                    if let sceneDepth = frame.sceneDepth {
                        if tempDepthConverter!.pixelBufferPool != nil {
                            var depthPixelBuffer: CVPixelBuffer?
                            if CVPixelBufferPoolCreatePixelBuffer(nil, tempDepthConverter!.pixelBufferPool!, &depthPixelBuffer) == kCVReturnSuccess {
                                let depthImage = CIImage(cvPixelBuffer: frame.sceneDepth!.depthMap)
                                context.render(depthImage, to: depthPixelBuffer!)
                                
                                if (streamClosed) { return }
                                tempDepthConverter!.append(depthPixelBuffer!, withPresentationTime: time)
                            } else {
                                print("Depth pixel buffer alloc failed")
                            }
                            
                        } else {
                            print("No depth pixel buffer pool")
                        }
                    } else {
                        print("No scene depth")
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

                        if (streamClosed) { return }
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
                positionMetadata.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.targetPosition.camera_space", keySpace: .quickTimeMetadata)
                positionMetadata.dataType = String(kCMMetadataBaseDataType_JSON)
                positionMetadata.value = [
                    "x": targetPosition.x,
                    "y": targetPosition.y,
                    "z": targetPosition.z
                ] as NSDictionary
                
                let cameraRotationMetadata = AVMutableMetadataItem()
                cameraRotationMetadata.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.euler_rotation", keySpace: .quickTimeMetadata)
                cameraRotationMetadata.dataType = String(kCMMetadataBaseDataType_JSON)
                cameraRotationMetadata.value = [
                    "x": frame.camera.eulerAngles.x,
                    "y": frame.camera.eulerAngles.y,
                    "z": frame.camera.eulerAngles.z
                ] as NSDictionary
                
                let cameraPositionMetadata = AVMutableMetadataItem()
                cameraPositionMetadata.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.position", keySpace: .quickTimeMetadata)
                cameraPositionMetadata.dataType = String(kCMMetadataBaseDataType_JSON)
                cameraPositionMetadata.value = [
                    "x": frame.camera.transform.columns.3.x,
                    "y": frame.camera.transform.columns.3.y,
                    "z": frame.camera.transform.columns.3.z
                ] as NSDictionary
                
                var items: [AVMutableMetadataItem] = [positionMetadata, cameraRotationMetadata, cameraPositionMetadata]
                
                if let exposureBias = frame.exifData["ExposureBiasValue"] as? NSNumber {
                    let exposureBiasMeta = AVMutableMetadataItem()
                    exposureBiasMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.exposure_bias", keySpace: .quickTimeMetadata)
                    exposureBiasMeta.dataType = String(kCMMetadataBaseDataType_Float32)
                    exposureBiasMeta.value = exposureBias
                    items.append(exposureBiasMeta)
                }
                
                if let focalLength = frame.exifData["FocalLength"] as? NSNumber {
                    let focalLengthMeta = AVMutableMetadataItem()
                    focalLengthMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.focal_length", keySpace: .quickTimeMetadata)
                    focalLengthMeta.dataType = String(kCMMetadataBaseDataType_Float32)
                    focalLengthMeta.value = focalLength
                    items.append(focalLengthMeta)
                }
                
                if let exposureTime = frame.exifData["ExposureTime"] as? NSNumber {
                    let exposureTimeMeta = AVMutableMetadataItem()
                    exposureTimeMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.exposure_time", keySpace: .quickTimeMetadata)
                    exposureTimeMeta.dataType = String(kCMMetadataBaseDataType_Float32)
                    exposureTimeMeta.value = exposureTime
                    items.append(exposureTimeMeta)
                }
                
                if let apertureValue = frame.exifData["ApertureValue"] as? NSNumber {
                    let apertureValueMeta = AVMutableMetadataItem()
                    apertureValueMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.aperture_value", keySpace: .quickTimeMetadata)
                    apertureValueMeta.dataType = String(kCMMetadataBaseDataType_Float32)
                    apertureValueMeta.value = apertureValue
                    items.append(apertureValueMeta)
                }

                if let whiteBalance = frame.exifData["WhiteBalance"] as? NSNumber {
                    let whiteBalanceMeta = AVMutableMetadataItem()
                    whiteBalanceMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.white_balance", keySpace: .quickTimeMetadata)
                    whiteBalanceMeta.dataType = String(kCMMetadataBaseDataType_Float32)
                    whiteBalanceMeta.value = whiteBalance
                    items.append(whiteBalanceMeta)
                }
                
                if let shutterSpeed = frame.exifData["ShutterSpeedValue"] as? NSNumber {
                    let shutterSpeedMeta = AVMutableMetadataItem()
                    shutterSpeedMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.shutter_speed", keySpace: .quickTimeMetadata)
                    shutterSpeedMeta.dataType = String(kCMMetadataBaseDataType_Float32)
                    shutterSpeedMeta.value = shutterSpeed
                    items.append(shutterSpeedMeta)
                }

                if let brightness = frame.exifData["BrightnessValue"] as? NSNumber {
                    let brightnessMeta = AVMutableMetadataItem()
                    brightnessMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.brightness", keySpace: .quickTimeMetadata)
                    brightnessMeta.dataType = String(kCMMetadataBaseDataType_Float32)
                    brightnessMeta.value = brightness
                    items.append(brightnessMeta)
                }

                let viewMatrixMeta = AVMutableMetadataItem()
                viewMatrixMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.camera.view_matrix", keySpace: .quickTimeMetadata)
                viewMatrixMeta.dataType = String(kCMMetadataBaseDataType_JSON)
                viewMatrixMeta.value = ContainerWriter.matrix4x4toDict(frame.camera.viewMatrix(for: .portrait))
                items.append(viewMatrixMeta)
                
                if (streamClosed) { return }
                tempPositionConverter.append(AVTimedMetadataGroup(items: items, timeRange: CMTimeRange(start: time, duration: .invalid)))
            } else {
                print("Position converter not ready")
            }
            lastFrameTime = time
        }
    }
    
    struct TrackInfrastructure {
        let track: AVAssetTrack
        let writer: AVAssetWriterInput
        let reader: AVAssetReaderTrackOutput
        var finished = false
        
        init(track: AVAssetTrack)
        {
            self.track = track
            writer = AVAssetWriterInput(mediaType: track.mediaType, outputSettings: nil)
            writer.performsMultiPassEncodingIfSupported = true
            reader = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        }
    }
    func writeMetadata(previewImage: UIImage, recycleType: String, recycleLogo: UIImage?, analysis: Task<[AnalysisSample], any Error>, delegate: MetadataWriterProgressDelegate? = nil) async
    {
        self.recycleLogo = recycleLogo
        self.recycleType = recycleType
        
        let recycleCodeMeta = AVMutableMetadataItem()
        recycleCodeMeta.identifier = AVMetadataIdentifier.commonIdentifierSubject
        recycleCodeMeta.value = NSString(utf8String: "Trash with recycling code: \(recycleType)")
        
        var previewImageMeta: AVMutableMetadataItem? = AVMutableMetadataItem()
        previewImageMeta!.identifier = AVMetadataIdentifier.commonIdentifierArtwork
        previewImageMeta!.value = previewImage.jpegData(compressionQuality: 0.95)! as NSData
        
        var symbolImageMeta: AVMutableMetadataItem? = nil
        if let logo = recycleLogo {
            if let png = logo.jpegData(compressionQuality: 0.95) {
                symbolImageMeta = AVMutableMetadataItem()
                symbolImageMeta!.identifier = AVMetadataIdentifier("mdta/nl.delftsolutions.trashScan.symbol_image")
                symbolImageMeta!.value = png as NSData
            }
        }
        
        let _ = await Task(priority: .high) {
            var sampleQueue = try await analysis.result.get()
            
            let asset = AVURLAsset(url: previewURL!)
            let duration = try await asset.load(.duration)
            let reader = try! AVAssetReader(asset: asset)
            let videoTracks = try await reader.asset.loadTracks(withMediaType: .video);
            let metaTracks = try await reader.asset.loadTracks(withMediaType: .metadata);
            
            if FileManager.default.fileExists(atPath: resultPath.path) {
                try FileManager.default.removeItem(at: resultPath)
            }
            let writer = try AVAssetWriter(outputURL: resultPath, fileType: .mov)
            writer.shouldOptimizeForNetworkUse = false
            writer.overallDurationHint = duration
            writer.metadata = try await asset.load(.metadata)
            
            writer.metadata.append(recycleCodeMeta)
            if let previewImage = previewImageMeta {
                writer.metadata.append(previewImage)
            }
            
            var trackInfrastructure: [TrackInfrastructure] = []
            
            videoTracks.forEach { track in
                let item = TrackInfrastructure(track: track)
                trackInfrastructure.append(item)
                writer.add(item.writer)
                reader.add(item.reader)
            }
            metaTracks.forEach { track in
                let item = TrackInfrastructure(track: track)
                trackInfrastructure.append(item)
                writer.add(item.writer)
                reader.add(item.reader)
            }
            
            let barcodeSpec: NSDictionary = [
                kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
                "mdta/nl.delftsolutions.trashScan.barcode",
                kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
                kCMMetadataBaseDataType_JSON
            ]
            let textElementSpec: NSDictionary = [
                kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
                "mdta/nl.delftsolutions.trashScan.text_element",
                kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
                kCMMetadataBaseDataType_JSON
            ]
            let classificationSpec: NSDictionary = [
                kCMMetadataFormatDescriptionMetadataSpecificationKey_Identifier as NSString:
                "mdta/nl.delftsolutions.trashScan.classification",
                kCMMetadataFormatDescriptionMetadataSpecificationKey_DataType as NSString:
                kCMMetadataBaseDataType_JSON
            ]

            var formatDescription: CMMetadataFormatDescription?
            let generatedDescriptionResult = CMMetadataFormatDescriptionCreateWithMetadataSpecifications(
                allocator: nil,
                metadataType: kCMMetadataFormatType_Boxed,
                metadataSpecifications: [
                    barcodeSpec,
                    textElementSpec,
                    classificationSpec,
                ] as CFArray,
                formatDescriptionOut: &formatDescription
            )
            guard generatedDescriptionResult == 0 else {
                print("Error during metadata registration: \(generatedDescriptionResult)")
                throw NSError(domain: "", code: 0, userInfo: nil)
            }
            
            let additionalMetaInput = AVAssetWriterInput(mediaType: .metadata, outputSettings: nil, sourceFormatHint: formatDescription)
            let additionalMetaConverter = AVAssetWriterInputMetadataAdaptor(assetWriterInput: additionalMetaInput)
            additionalMetaInput.performsMultiPassEncodingIfSupported = true
            writer.add(additionalMetaInput)
            
            reader.startReading()
            writer.startWriting()
            writer.startSession(atSourceTime: .zero)
            
            let sampleCount = Double(sampleQueue.count)
            
            var finished = false
            while !finished {
                finished = true
                
                if sampleQueue.count > 0 && additionalMetaInput.isReadyForMoreMediaData {
                    if let delegate = delegate {
                        delegate.onMetadataWriterProgress((1.0 - Double(sampleQueue.count) / sampleCount) * 0.9)
                    }
                    
                    let nextSample = sampleQueue.removeFirst()
                    
                    var items: [AVMetadataItem] = []
                    
                    nextSample.barcodes.forEach { barcode in
                        let barcodeMeta = AVMutableMetadataItem()
                        barcodeMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.barcode", keySpace: .quickTimeMetadata)
                        barcodeMeta.dataType = String(kCMMetadataBaseDataType_JSON)
                        barcodeMeta.value = [
                            "type": barcode.symbology,
                            "value": barcode.payloadStringValue as Any
                        ] as NSDictionary
                        
                        items.append(barcodeMeta)
                    }
                    
                    nextSample.textElements.forEach { textElement in
                        let textMeta = AVMutableMetadataItem()
                        textMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.text_element", keySpace: .quickTimeMetadata)
                        textMeta.dataType = String(kCMMetadataBaseDataType_JSON)
                        var boundingBox: NSDictionary?
                        if let computedBox = try? textElement.boundingBox(for: textElement.string.startIndex..<textElement.string.endIndex) {
                            boundingBox = [
                                "top": computedBox.topLeft.y as NSNumber,
                                "left": computedBox.topLeft.x as NSNumber,
                                "bottom": computedBox.bottomRight.y as NSNumber,
                                "right": computedBox.bottomRight.x as NSNumber,
                            ] as NSDictionary
                        }
                        textMeta.value = [
                            "text": textElement.string,
                            "confidence": textElement.confidence,
                            "boundingBox": boundingBox as Any,
                            
                        ] as NSDictionary
                        
                        items.append(textMeta)

                    }
                    
                    let classificationMeta = AVMutableMetadataItem()
                    classificationMeta.identifier = AVMetadataItem.identifier(forKey: "nl.delftsolutions.trashScan.classification", keySpace: .quickTimeMetadata)
                    classificationMeta.dataType = String(kCMMetadataBaseDataType_JSON)
                    classificationMeta.value = [
                        "classification": nextSample.classification.identifier,
                        "confidence": nextSample.classification.confidence
                    ] as NSDictionary
                    items.append(classificationMeta)
                    
                    additionalMetaConverter.append(AVTimedMetadataGroup(items: items, timeRange: CMTimeRange(start: nextSample.timeStamp, duration: .invalid)))
                    
                    if sampleQueue.count == 0 {
                        additionalMetaInput.markAsFinished()
                    } else {
                        finished = false
                    }
                }
                
                trackInfrastructure.indices.forEach {
                    let track = trackInfrastructure[$0]
                    if track.finished { return }
                    
                    if track.writer.isReadyForMoreMediaData {
                        let buffer = track.reader.copyNextSampleBuffer()
                        
                        guard let buffer else {
                            trackInfrastructure[$0].finished = true
                            track.writer.markAsFinished()
                            return
                        }
                        
                        finished = false
                        track.writer.append(buffer)
                    }
                }
            }
            
            reader.cancelReading()
            await writer.finishWriting()
            if let delegate = delegate {
                delegate.onMetadataWriterProgress(1)
                delegate.onMetadataWritten(video: resultPath)
            }
            
            return 0
        }.result
        
    }
    
    func analyzeRecordedData(delegate: AnalysisProgressDelegate? = nil) -> Task<[AnalysisSample], any Error>
    {
        print("Start analysis")
        return Task(priority: .low) { () -> [AnalysisSample] in
            let timeoutSeconds = UserDefaults.standard.double(forKey: "analysis_timeout_preference")
            let timeout = timeoutSeconds > 0 ? timeoutSeconds : 480.0
            let startTime = Date()
            
            let asset = AVURLAsset(url: previewURL!)
            let duration = try await asset.load(.duration)
            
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
            
            var buffer = output.copyNextSampleBuffer()
            if buffer == nil {
                throw ContainerError.VideoOpenError
            }
            
            var result: [AnalysisSample] = []
            
            // Read settings
            let textRecognitionLevel = UserDefaults.standard.string(forKey: "text_recognition_level_preference") ?? "fast"
            let disableClassification = UserDefaults.standard.bool(forKey: "disable_classification_preference")
            
            while buffer != nil {
                try Task.checkCancellation()
                
                // Check timeout
                let elapsed = Date().timeIntervalSince(startTime)
                if elapsed > timeout {
                    print("Analysis timeout after \(elapsed) seconds")
                    throw ContainerError.ReadFailedError
                }

                let curTime = buffer!.presentationTimeStamp
                
                let qrRequest = VNDetectBarcodesRequest()
                var requests: [VNRequest] = [qrRequest]
                
                // Conditionally add text recognition request
                var textRequest: VNRecognizeTextRequest? = nil
                if textRecognitionLevel != "off" {
                    textRequest = VNRecognizeTextRequest()
                    if textRecognitionLevel == "accurate" {
                        textRequest!.recognitionLevel = .accurate
                    } else {
                        textRequest!.recognitionLevel = .fast
                    }
                    textRequest!.automaticallyDetectsLanguage = true
                    requests.append(textRequest!)
                }
                
                // Conditionally add classification request
                var classificationRequest: VNClassifyImageRequest? = nil
                if !disableClassification {
                    classificationRequest = VNClassifyImageRequest()
                    requests.append(classificationRequest!)
                }
                
                let visionHandler = VNImageRequestHandler(cmSampleBuffer: buffer!)
                try visionHandler.perform(requests)
                
                let sampleResult = AnalysisSample()
                sampleResult.timeStamp = curTime
                sampleResult.barcodes = qrRequest.results ?? []
                if let classification = classificationRequest?.results?.first {
                    sampleResult.classification = classification
                }
                if let textResults = textRequest?.results {
                    textResults.forEach { (result) in
                        if let topCandidate = result.topCandidates(1).first {
                            sampleResult.textElements.append(topCandidate)
                        }
                    }
                }
                
                result.append(sampleResult)
                
                let progress = curTime.seconds / duration.seconds
                if let delegate = delegate {
                    delegate.onAnalysisProgress(progress)
                }
                
                buffer = output.copyNextSampleBuffer()
            }
            if reader.status == .failed {
                throw ContainerError.ReadFailedError
            }
            
            if let delegate = delegate {
                delegate.onAnalysisProgress(1)
            }
            
            return result
        }
    }
}
