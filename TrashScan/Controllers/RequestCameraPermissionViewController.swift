//
//  OnboardingController.swift
//  TrashScan
//
//  Created by Max Maton on 08/07/2025.
//

import UIKit
import AVFoundation

class RequestCameraPermissionViewController : UIViewController
{
    @IBAction func startScanner(_ sender: Any)
    {
        let storyboard = UIStoryboard(name: "Scanner", bundle: nil)
        let vc = storyboard.instantiateInitialViewController()!
        present(vc, animated: true, completion: nil)
    }
    
    @IBAction func requestCameraPermission(_ sender: Any)
    {
        let state = AVCaptureDevice.authorizationStatus(for: .video)
        if state == .authorized {
            performSegue(withIdentifier: "onAuthorized", sender: sender)
            return
        }
        
        if state == .denied {
            performSegue(withIdentifier: "onDenied", sender: sender)
            return
        }
        
        if state == .restricted {
            performSegue(withIdentifier: "onRestricted", sender: sender)
            return
        }
        
        AVCaptureDevice.requestAccess(for: .video) { granted in
            DispatchQueue.main.async {
                if granted {
                    self.performSegue(withIdentifier: "onAuthorized", sender: sender)
                } else {
                    self.performSegue(withIdentifier: "onDenied", sender: sender)
                }
            }
        }
    }
}
