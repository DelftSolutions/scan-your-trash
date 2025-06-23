//
//  RequestMetadataView.swift
//  TrashScan
//
//  Created by Max Maton on 30/05/2025.
//

import UIKit

protocol RequestMetadataViewControllerDelegate
{
    func requestMetadataViewDidClose(_ viewController: RequestMetadataViewController);
}

@IBDesignable class RequestMetadataViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate
{
    var delegate: RequestMetadataViewControllerDelegate? = nil
    @IBOutlet var logoImageView: UIImageView!
    
    @IBAction func didTapLogoImageView(_ sender: Any)
    {
        print("click")
        let pickerController = UIImagePickerController()
        pickerController.delegate = self
        pickerController.sourceType = .camera
        pickerController.allowsEditing = false
        pickerController.cameraCaptureMode = .photo
        self.present(pickerController, animated: true)
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        if let delegate = delegate {
            delegate.requestMetadataViewDidClose(self)
        }
    }
}
