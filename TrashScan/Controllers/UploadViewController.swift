//
//  PreviewSubmisisonViewController.swift
//  TrashScan
//
//  Created by Max Maton on 25/06/2025.
//

import UIKit
import AWSS3
import AWSClientRuntime
import Network
import Smithy
import SmithyStreams
import SmithyHTTPAPI
import AWSSDKIdentity
import Sentry

final class StreamWrapper: Smithy.Stream {
    init(_ originalStream: Smithy.Stream, onProgress: @escaping @Sendable (Int?, Int) -> Void)
    {
        self.originalStream = originalStream
        self.onProgress = onProgress
    }
    
    let originalStream: Smithy.Stream
    let onProgress: @Sendable (Int?, Int) -> Void
    
    var position: Data.Index {
        get
        {
            return originalStream.position
        }
    }
    
    var length: Int? {
        get {
            return originalStream.length
        }
    }
    
    var isEmpty: Bool {
        get {
            return originalStream.isEmpty
        }
    }
    
    var isSeekable: Bool {
        get {
            return originalStream.isSeekable
        }
    }
    
    func read(upToCount count: Int) throws -> Data? {
        let result = try originalStream.read(upToCount: count)
        DispatchQueue.main.async {
            self.onProgress(self.length, self.position)
        }
        return result
    }
    
    func readAsync(upToCount count: Int) async throws -> Data? {
        let result = try await originalStream.readAsync(upToCount: count)
        DispatchQueue.main.async {
            self.onProgress(self.length, self.position)
        }
        return result
    }
    
    func readToEnd() throws -> Data? {
        return try originalStream.readToEnd()
    }
    
    func readToEndAsync() async throws -> Data? {
        return try await originalStream.readToEndAsync()
    }
    
    func write(contentsOf data: Data) throws {
        try originalStream.write(contentsOf: data)
    }
    
    func close() {
        originalStream.close()
    }
    
    func closeWithError(_ error: any Error) {
        originalStream.closeWithError(error)
    }
    
    
}

class UploadViewController: SharableViewController {
    @IBOutlet weak var analysisProgressView: UIProgressView?
    @IBOutlet weak var uploadProgressView: UIProgressView?
    @IBOutlet weak var analysisCompletionImage: UIImageView?
    @IBOutlet weak var uploadCompletionImage: UIImageView?
    @IBOutlet weak var continueButton: UIButton!
    @IBOutlet weak var pandaImage: UIImageView?
    @IBOutlet weak var conveyorBeltView: ConveyorBeltView?

    let networkMonitor = NWPathMonitor()
    var path: NWPath?
    
    var isUploading = false
    var isUploadFailed = false
    var sampleType: String?
    var sampleTypeGiven = false
    var uploadTask: Task<Void, any Error>?
    
    override func viewDidLoad() {
        super.viewDidLoad()
     
        networkMonitor.pathUpdateHandler = onNetworkChange
        networkMonitor.start(queue: .main)
        
        analysisProgressView?.progress = 0
        uploadProgressView?.progress = 0
        uploadCompletionImage?.isHidden = true
        
        guard let nav = navigationController as? ScannerNavigationController else { return }
        nav.sendDataTo(viewController: self)
        
        if let conveyor = conveyorBeltView {
            do {
                let fileManager = FileManager.default
                let appDir = try fileManager.url(for: .applicationSupportDirectory,
                                               in: .userDomainMask,
                                               appropriateFor: nil, create: true)
                let sampleIconsDir = appDir.appendingPathComponent("SampleIcons")
                try fileManager.createDirectory(atPath: sampleIconsDir.path, withIntermediateDirectories: true, attributes: nil)
                var iconFiles = try fileManager.contentsOfDirectory(atPath: sampleIconsDir.path)
                iconFiles.shuffle()
                let iconFilesSpan = iconFiles.prefix(100)
                for file in iconFilesSpan {
                    if file.hasSuffix(".png") {
                        if let iconImage = UIImage(contentsOfFile: "\(sampleIconsDir.path)/\(file)") {
                            conveyor.sourceImages.append(iconImage)
                        } else {
                            try fileManager.removeItem(atPath: "\(sampleIconsDir.path)/\(file)")
                        }
                    }
                }
                #if targetEnvironment(simulator)
                conveyor.sourceImages = [
                    UIImage(named: "CameraIcon"),
                    UIImage(named: "CorrectIcon"),
                    UIImage(named: "NetworkIcon"),
                    UIImage(named: "ProcessingIcon"),
                    UIImage(named: "RecyclingIconSmall"),
                    UIImage(named: "WarningIcon"),
                ].compactMap { $0 }
                #endif
            } catch {
                print("Loading icons failed: \(error)")
            }
        }

        
        #if targetEnvironment(simulator)
        scannerAnalysisProgress(progress: 1.0)
        analysisCompletionImage?.image = UIImage(named: "CorrectIcon")
        self.uploadProgressView?.progress = 0.612
        uploadCompletionImage?.image = UIImage(named: "ProcessingIcon")
        uploadCompletionImage?.isHidden = false
        #endif
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        
        if let nav = navigationController {
            var controller: [UIViewController] = []
            for vc in nav.viewControllers {
                controller.append(vc)
                if vc is ScannerViewController {
                    break
                }
            }
            if let storyboard = storyboard {
                let abortController = storyboard.instantiateViewController(withIdentifier: "abort_upload")
                if let casted = abortController as? CancelViewController {
                    casted.destinationController = "upload"
                }
                controller.append(abortController)
            }
            controller.append(self)
            
            nav.viewControllers = controller
        }
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        
        uploadTask?.cancel()
    }
    
    func onNetworkChange(path: NWPath) {
        self.path = path
        
        guard !isUploading else { return }
        guard resultVideo != nil else { return }
        
        tryStartUploadVideo()
    }
    
    func tryStartUploadVideo()
    {
        continueButton?.isEnabled = false

        guard let resultUrl = resultVideo else { return }
        guard sampleTypeGiven else { return }
        guard let path = path else { return }

        guard !isUploading else { return }
        isUploading = true
        
        let bytesize = try? FileManager.default.attributesOfItem(atPath: resultUrl.path)[.size]
        var mbsize: Int? = nil
        if let bytesize = bytesize {
            let mbfloat = Float(bytesize as! Int) / 1024.0 / 1024.0
            mbsize = Int(ceil(mbfloat))
        }
        
        if path.isConstrained {
            let template = NSLocalizedString("This will upload this video of %d MB over a constrained connection. Are you sure?", comment: "")
            let alert = UIAlertController(title: NSLocalizedString("Constrained Bandwidth", comment: ""), message: String(format: template, mbsize ?? 500), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default, handler: { (_) in
                self.startUploadVideo()
            }))
            alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: { (_) in
                self.failVideoUpload()
            }))
            self.present(alert, animated: true)
            return
        }
        if path.isExpensive {
            let template = NSLocalizedString("This will upload this video of %d MB over an expensive connection. Are you sure?", comment: "")
            let alert = UIAlertController(title: NSLocalizedString("Expensive Bandwidth", comment: ""), message: String(format: template, mbsize ?? 500), preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: NSLocalizedString("OK", comment: ""), style: .default, handler: { (_) in
                self.startUploadVideo()
            }))
            alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel, handler: { (_) in
                self.failVideoUpload()
            }))
            self.present(alert, animated: true)
            return
        }
        
        self.startUploadVideo()
    }
    
    func startUploadVideo()
    {
        uploadCompletionImage?.image = UIImage(named: "ProcessingIcon")
        uploadCompletionImage?.isHidden = false
        pandaImage?.image = UIImage(named: "Panda_processing")
        print("uploading video")
        
        let bucket = UserDefaults.standard.string(forKey: "storage_bucket_preference") ?? ""
        let accessKey = UserDefaults.standard.string(forKey: "storage_key_preference") ?? ""
        let secretKey = UserDefaults.standard.string(forKey: "storage_secret_preference") ?? ""
        let endpointStr = UserDefaults.standard.string(forKey: "storage_server_preference") ?? "https://0.0.0.0"
        let regionStr = UserDefaults.standard.string(forKey: "storage_region_preference") ?? "unknown"
        
        let config = try! S3Client.S3ClientConfiguration(
            awsCredentialIdentityResolver: StaticAWSCredentialIdentityResolver(
                AWSCredentialIdentity(
                    accessKey: accessKey,
                    secret: secretKey,
                )
            ),
            region: regionStr,
            endpoint: endpointStr,
        )
        let client = S3Client(config: config)
        
        let uuid = UUID()
        var uploadKey = "unknown/\(uuid.uuidString).mov"
        if let description = sampleType {
            uploadKey = "\(description)/\(uuid.uuidString).mov"
        }
        
        let fileHandle = FileHandle(forReadingAtPath: resultVideo!.path())
        guard let fileHandle = fileHandle else {
            print("Open file failed")
            failVideoUpload()
            return
        }
        let stream = StreamWrapper(FileStream(fileHandle: fileHandle)) { fullSize, progress in
            Task { @MainActor in
                self.uploadProgressView?.progress = (Float(progress) / Float(fullSize ?? 512 * 1024 * 1024)) * 0.95
            }
        }
        
        let input = PutObjectInput(
            body: ByteStream.stream(stream),
            bucket: bucket,
            contentType: "video/quicktime",
            key: uploadKey,
        )
        print("start")
        uploadTask = Task {
            do {
                _ = try await client.putObject(input: input)
                DispatchQueue.main.async {
                    self.uploadCompletionImage?.image = UIImage(named: "CorrectIcon")
                    self.pandaImage?.image = UIImage(named: "Panda_happy")
                    self.continueButton?.setTitle(NSLocalizedString("continue", comment: "Upload continue button"), for: .normal)
                    self.continueButton?.isEnabled = true
                    self.uploadProgressView?.progress = 1
                }
            } catch {
                print(error)
                Sentry.SentrySDK.capture(error: error)
                DispatchQueue.main.async {
                    self.failVideoUpload()
                }
            }
        }
    }
    
    func failVideoUpload() {
        print("Failed upload")
        isUploadFailed = true
        
        uploadCompletionImage?.image = UIImage(named: "WarningIcon")
        uploadCompletionImage?.isHidden = false
        pandaImage?.image = UIImage(named: "Panda_notAvailable")
        
        //continueButton?.setTitle(NSLocalizedString("retry upload", comment: "Upload retry button"), for: .normal)
        continueButton?.isEnabled = true
    }
    
    @IBAction func nextButtonTapped() {
        if !isUploading && !isUploadFailed {
            performSegue(withIdentifier: "on_complete", sender: nil)
            return
        }
        
        isUploadFailed = false
        isUploading = false
        
        tryStartUploadVideo()
    }
    
    override func scannerVideoResultCreated(video: URL) {
        super.scannerVideoResultCreated(video: video)
        
        analysisCompletionImage?.image = UIImage(named: "CorrectIcon")
        
        tryStartUploadVideo()
    }
    
    override func scannerAnalysisProgress(progress: Double) {
        super.scannerAnalysisProgress(progress: progress)
        
        analysisProgressView?.progress = Float(progress)
    }
    
    override func scannerRecycleTypeProvided(recycleType: String?) {
        super.scannerRecycleTypeProvided(recycleType: recycleType)
        
        sampleType = recycleType
        sampleTypeGiven = true
        
        tryStartUploadVideo()
    }
    
    override func scannerVideoPreviewCreated(video: URL, previewImage: UIImage) {
        super.scannerVideoPreviewCreated(video: video, previewImage: previewImage)
        
        do {
            let fileManager = FileManager.default
            let appDir = try fileManager.url(for: .applicationSupportDirectory,
                                             in: .userDomainMask,
                                             appropriateFor: nil, create: true)
            let sampleIconsDir = appDir.appendingPathComponent("SampleIcons")
            try fileManager.createDirectory(atPath: sampleIconsDir.path, withIntermediateDirectories: true, attributes: nil)
                        
            
            let imageSource = CGImageSourceCreateWithData(previewImage.pngData()! as CFData, nil)!
            let downsampledOptions = [kCGImageSourceCreateThumbnailFromImageAlways: false,
                                              kCGImageSourceShouldCacheImmediately: false,
                                        kCGImageSourceCreateThumbnailWithTransform: true,
                                               kCGImageSourceThumbnailMaxPixelSize: 256] as CFDictionary
            let downsampledImage = UIImage(cgImage: CGImageSourceCreateThumbnailAtIndex(imageSource, 0, downsampledOptions)!)
            
            let fileURL = sampleIconsDir.appendingPathComponent("\(UUID()).png")
            try downsampledImage.pngData()!.write(to: fileURL)
            
            conveyorBeltView?.sourceImages.append(downsampledImage)
            conveyorBeltView?.items.append(ConveyorItem(downsampledImage, startTime: conveyorBeltView?.time ?? 0, scale: 2.0))
            conveyorBeltView?.nextItemGenerationTime = (conveyorBeltView?.time ?? 0) + 1.0
        } catch {
            print("Saving icon failed: \(error)")
        }
    }
}
