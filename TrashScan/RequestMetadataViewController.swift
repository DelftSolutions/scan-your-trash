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
    
    func requestMetadataViewDidComplete(_ viewController: RequestMetadataViewController, plasticType: String, image: UIImage?)
}

@IBDesignable class RequestMetadataViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate
{
    var delegate: RequestMetadataViewControllerDelegate? = nil
    var suppressCloseCallback = false
    var result: UIImage? = nil
    @IBOutlet weak var logoImageView: UIImageView!
    @IBOutlet weak var plasticTypeTextField: UITextField!
    
    @IBAction func didTapLogoImageView(_ sender: Any)
    {
        let pickerController = UIImagePickerController()
        pickerController.delegate = self
        pickerController.sourceType = .camera
        pickerController.allowsEditing = false
        pickerController.cameraCaptureMode = .photo
        pickerController.cameraDevice = .rear
        suppressCloseCallback = true
        self.present(pickerController, animated: true)
    }
    
    override func viewDidAppear(_ animated: Bool) {
        if let presentation = sheetPresentationController {
            presentation.prefersGrabberVisible = true
        }
    }
    
    @IBAction func didTouchBackground(_ sender: Any)
    {
        self.view.endEditing(false)
    }
    
    @IBAction func submitMetadata(_ sender: Any)
    {
        let plasticType = plasticTypeTextField.text ?? ""
        if let delegate = delegate {
            suppressCloseCallback = true
            delegate.requestMetadataViewDidComplete(self, plasticType: plasticType, image: self.result)
        }
    }
    
    override func viewDidDisappear(_ animated: Bool) {
        if let delegate = delegate {
            if !suppressCloseCallback {
                delegate.requestMetadataViewDidClose(self)
            }
        }
    }
    
    func imagePickerController(_ controller: UIImagePickerController, didFinishPickingMediaWithInfo: [UIImagePickerController.InfoKey : Any])
    {
        suppressCloseCallback = false
        let image = didFinishPickingMediaWithInfo[UIImagePickerController.InfoKey.originalImage] as! UIImage
        logoImageView.image = image
        self.result = image
        controller.dismiss(animated: true)
        
    }
    
    func imagePickerControllerDidCancel(_ controller: UIImagePickerController)
    {
        suppressCloseCallback = false
        controller.dismiss(animated: true)
    }
    
}
