//
//  SkippableOnboardingViewController.swift
//  TrashScan
//
//  Created by Max Maton on 23/07/2025.
//

import UIKit
import CoreLocation
import AVFoundation

class SkippableOnboardingViewController : UIViewController
{
    
    @IBAction func skipOnboarding(_ sender: Any) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .denied {
            self.performSegue(withIdentifier: "onCameraDenied", sender: self)
            return
        }
        if status == .restricted {
            self.performSegue(withIdentifier: "onCameraRestricted", sender: self)
            return
        }
        if status == .notDetermined {
            self.performSegue(withIdentifier: "requestCameraPermission", sender: self)
            return
        }
        
        let locationManager = CLLocationManager()
        if locationManager.authorizationStatus == .notDetermined {
            self.performSegue(withIdentifier: "requestLocationPermission", sender: self)
            return
        }
        
        self.performSegue(withIdentifier: "startScanner", sender: self)
    }
}
