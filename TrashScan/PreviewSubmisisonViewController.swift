//
//  PreviewSubmisisonViewController.swift
//  TrashScan
//
//  Created by Max Maton on 25/06/2025.
//

import UIKit
import AVKit
import AWSS3
import Network

protocol PreviewSubmissionViewControllerDelegate
{
    func previewViewDidClose(_ viewController: PreviewSubmisisonViewController)
}

class PreviewSubmisisonViewController: UIViewController {
    @IBOutlet weak var videoPlayerPlaceholder: UIView!
    @IBOutlet weak var progressBar: UIProgressView!
    @IBOutlet weak var shareButton: UIBarButtonItem!
    @IBOutlet weak var uploadButton: UIButton!
    @IBOutlet weak var permissionToggle: UISwitch!
    @IBOutlet weak var materialDescriptionLabel: UILabel!
    @IBOutlet weak var materialRecyclabilityLabel: UILabel!
    @IBOutlet weak var recyclingCodeView: RecyclingCodeView!
    
    var videoPlayer =  AVPlayerViewController()
    var test: AVQueuePlayer!
    var delegate: PreviewSubmissionViewControllerDelegate?
    var looper: AVPlayerLooper?
    var shareVideoURL: URL?
    var videoWriteFinished = false
    var sampleDescription: RecyclingCode?
    let uuid = UUID()
    let networkMonitor = NWPathMonitor()
    var path: NWPath?
    
    override func viewDidLoad() {
        super.viewDidLoad()
        
        videoPlayer.allowsPictureInPicturePlayback = false
        videoPlayer.videoGravity = .resizeAspect
        videoPlayer.willMove(toParent: self)
        videoPlayer.view.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(videoPlayer.view)
        view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .top, relatedBy: .equal, toItem: videoPlayerPlaceholder, attribute: .top, multiplier: 1, constant: 0))
        view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .left, relatedBy: .equal, toItem: videoPlayerPlaceholder, attribute: .left, multiplier: 1, constant: 0))
        view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .right, relatedBy: .equal, toItem: videoPlayerPlaceholder, attribute: .right, multiplier: 1, constant: 0))
        view.addConstraint(NSLayoutConstraint(item: videoPlayer.view!, attribute: .bottom, relatedBy: .equal, toItem: videoPlayerPlaceholder, attribute: .bottom, multiplier: 1, constant: 0))
        
        videoPlayer.speeds = [AVPlaybackSpeed(rate: 1.0, localizedName: "1x"), AVPlaybackSpeed(rate: 0.1, localizedName: "0.1x")]
        addChild(videoPlayer)
        videoPlayer.didMove(toParent: self)
        
        networkMonitor.pathUpdateHandler = self.onNetworkChange(path:)
        networkMonitor.start(queue: .global(qos: .background))
    }
    
    func onNetworkChange(path: NWPath) {
        DispatchQueue.main.async {
            self.path = path
            
            var image: String? = nil
            
            if path.usesInterfaceType(.wifi) {
                image = "wifi"
            }
            if path.usesInterfaceType(.cellular) {
                image = "antenna.radiowaves.left.and.right"
            }
            if path.status == .unsatisfied {
                image = "antenna.radiowaves.left.and.right.slash"
            }
            
            var config = self.uploadButton.configuration!
            config.image = nil
            if let key = image {
                config.image = UIImage(systemName: key)
            }
            self.uploadButton.configuration = config
            self.onPermissionToggled(self)
        }
    }
    
    func setVideo(url: URL, sampleDescription: RecyclingCode?) {
        shareVideoURL = url
        self.sampleDescription = sampleDescription
        materialDescriptionLabel.text = sampleDescription?.description ?? "Unknown"
        materialRecyclabilityLabel.text = sampleDescription?.recyclability ?? "We don't know what this is."
        recyclingCodeView.isHidden = sampleDescription == nil
        recyclingCodeView.recyclingCode = ""
        recyclingCodeView.recyclingIdentifier = ""
        if let code = sampleDescription?.code {
            recyclingCodeView.recyclingCode = String(code)
        }
        if let identifier = sampleDescription?.label {
            recyclingCodeView.recyclingIdentifier = identifier
        }
        
        
        let item = AVPlayerItem(url: url)
        let player = AVQueuePlayer(items: [])
        looper = AVPlayerLooper(player: player, templateItem: item)
        videoPlayer.player = player
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.play()
    }
    
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let presentation = sheetPresentationController {
            presentation.prefersGrabberVisible = true
        }
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        
        if let delegate = delegate {
            delegate.previewViewDidClose(self)
        }
    }
    
    @IBAction func shareVideo()
    {
        if let url = shareVideoURL {
            let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
            present(activity, animated: true)
        }
    }
    
    func onVideoWritingProgress(progress: Double) {
        DispatchQueue.main.async {
            self.progressBar.progress = Float(progress)
        }
    }
    
    func onVideoWritten(video: URL) {
        DispatchQueue.main.async {
            self.shareVideoURL = video
            self.videoWriteFinished = true
            self.progressBar.progress = 1.0
            self.uploadButton.isEnabled = true
            self.shareButton.isEnabled = true
            self.onPermissionToggled(self)
        }
    }
    
    @IBAction func onPermissionToggled(_ sender: Any)
    {
        if !videoWriteFinished {
            uploadButton.isEnabled = false
            return
        }
        
        if permissionToggle.isOn {
            uploadButton.isEnabled = true
            if let path = self.path {
                uploadButton.isEnabled = path.status != .unsatisfied
            }
        } else {
            uploadButton.isEnabled = false
        }
    }
    
    @IBAction func uploadVideo(_ sender: Any)
    {
        let bytesize = try? FileManager.default.attributesOfItem(atPath: shareVideoURL!.path)[.size]
        var mbsize: Int? = nil
        if let bytesize = bytesize {
            let mbfloat = Float(bytesize as! Int) / 1024.0 / 1024.0
            mbsize = Int(ceil(mbfloat))
        }
        if let path = self.path {
            if path.isConstrained {
                let alert = UIAlertController(title: "Constrained Bandwidth", message: "This will upload this video of \(mbsize ?? 500)MB over a constrained connection. Are you sure?", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default, handler: { (_) in
                    self.startUploadVideo()
                }))
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: { (_) in
                    
                }))
                self.present(alert, animated: true)
                return
            }
            if path.isExpensive {
                let alert = UIAlertController(title: "Expensive Bandwidth", message: "This will upload this video of \(mbsize ?? 500)MB over an expensive connection. Are you sure?", preferredStyle: .alert)
                alert.addAction(UIAlertAction(title: "OK", style: .default, handler: { (_) in
                    self.startUploadVideo()
                }))
                alert.addAction(UIAlertAction(title: "Cancel", style: .cancel, handler: { (_) in
                    
                }))
                self.present(alert, animated: true)
                return
            }
        }
        startUploadVideo()
    }
    
    func startUploadVideo()
    {
        print("uploading video")
        
        permissionToggle.isEnabled = false
        uploadButton.isEnabled = false
        var config = uploadButton.configuration!
        config.showsActivityIndicator = true
        uploadButton.configuration = config
        progressBar.progress = 0
        
        let bucket = UserDefaults.standard.string(forKey: "storage_bucket_preference") ?? ""
        let accessKey = UserDefaults.standard.string(forKey: "storage_key_preference") ?? ""
        let secretKey = UserDefaults.standard.string(forKey: "storage_secret_preference") ?? ""
        let endpointStr = UserDefaults.standard.string(forKey: "storage_server_preference") ?? "https://0.0.0.0"
        let endpoint = AWSEndpoint(urlString: endpointStr)
        let regionStr = UserDefaults.standard.string(forKey: "storage_region_preference") ?? "unknown"
        let region = regionStr.aws_regionTypeValue()
        
        let credentialProvider = AWSStaticCredentialsProvider(accessKey: accessKey, secretKey: secretKey)
        let configuration = AWSServiceConfiguration(region: region, endpoint: endpoint, credentialsProvider: credentialProvider)!
        AWSS3TransferUtility.register(with: configuration, forKey: "TrashScan")

        var uploadKey = "unknown/\(uuid.uuidString).mov"
        if let description = sampleDescription {
            uploadKey = "\(description.code)/\(uuid.uuidString).mov"
        }
        
        let transferUtility = AWSS3TransferUtility.s3TransferUtility(forKey: "TrashScan")!
        let delegate = AWSS3TransferUtilityUploadExpression()
        delegate.progressBlock = { task, progress in
            DispatchQueue.main.async {
                self.progressBar.progress = Float(progress.completedUnitCount) / Float(progress.totalUnitCount)
            }
        }
        print("start")
        let task = transferUtility.uploadFile(shareVideoURL!, bucket: bucket, key: uploadKey, contentType: "video/quicktime", expression: delegate) { task, error in
            
            if let error = error
            {
                print(error)
                DispatchQueue.main.async {
                    self.progressBar.progress = 0
                    
                    var buttonConfig = self.uploadButton.configuration!
                    buttonConfig.showsActivityIndicator = false
                    buttonConfig.title = "Failed"
                    self.uploadButton.configuration = buttonConfig
                    self.uploadButton.isEnabled = true
                    self.permissionToggle.isEnabled = true
                }
            } else {
                DispatchQueue.main.async {
                    self.progressBar.progress = 1
                    
                    var buttonConfig = self.uploadButton.configuration!
                    buttonConfig.showsActivityIndicator = false
                    buttonConfig.title = "Uploaded"
                    self.uploadButton.configuration = buttonConfig
                }
            }
        }
        print(task)
        print(task.isCancelled)
        print(task.isCompleted)
        print(task.isFaulted)
    }
}
