//
//  OnboardingController.swift
//  TrashScan
//
//  Created by Max Maton on 08/07/2025.
//

import UIKit
import CoreLocation

class RequestLocationPermissionViewController : UIViewController, CLLocationManagerDelegate
{
    let locationManager = CLLocationManager()
    var lastSender: Any?
    var didAskPermission = false
    
    override func viewDidLoad()
    {
        super.viewDidLoad()
        locationManager.delegate = self
    }
    
    @IBAction func requestLocationPermission(_ sender: Any)
    {
        if locationManager.authorizationStatus == .authorizedAlways || locationManager.authorizationStatus == .authorizedWhenInUse {
            UserDefaults.standard.set(false, forKey: "locationPermissionDenied")
            performSegue(withIdentifier: "onAuthorized", sender: sender)
            return
        }
        
        if locationManager.authorizationStatus == .denied || locationManager.authorizationStatus == .restricted {
            UserDefaults.standard.set(true, forKey: "locationPermissionDenied")
            performSegue(withIdentifier: "onDenied", sender: sender)
            return
        }
        
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.desiredAccuracy = kCLLocationAccuracyReduced
            didAskPermission = true
            locationManager.requestWhenInUseAuthorization()
            lastSender = sender
        }
    }
    
    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        if !didAskPermission {
            return
        }
        
        Task { @MainActor in
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                UserDefaults.standard.set(false, forKey: "locationPermissionDenied")
                performSegue(withIdentifier: "onAuthorized", sender: lastSender)
            } else {
                UserDefaults.standard.set(true, forKey: "locationPermissionDenied")
                performSegue(withIdentifier: "onDenied", sender: lastSender)
            }
        }
    }
}
