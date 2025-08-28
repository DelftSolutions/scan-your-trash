//
//  RequestMetadataView.swift
//  TrashScan
//
//  Created by Max Maton on 30/05/2025.
//

import UIKit

@IBDesignable class RequestMetadataViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate
{
    @IBOutlet weak var plasticTypeTextField: UITextField?
    @IBOutlet weak var continueButton: UIButton?
    var keyboardConstraints: [NSLayoutConstraint]!
    
    override func viewWillAppear(_ animated: Bool) {
        let notifier = NotificationCenter.default
        notifier.addObserver(self,
                             selector: #selector(keyboardWillShowNotification(_:)),
                             name: UIWindow.keyboardWillShowNotification,
                             object: nil)
        notifier.addObserver(self,
                             selector: #selector(keyboardWillHideNotification(_:)),
                             name: UIWindow.keyboardWillHideNotification,
                             object: nil)
        
        if keyboardConstraints == nil {
            keyboardConstraints = getConstraints(view: view).filter({ $0.identifier == "keyboard" })
        }
        
        keyboardWillHideNotification(nil)
    }
    
    override func viewWillDisappear(_ animated: Bool) {
        let notifier = NotificationCenter.default
        notifier.removeObserver(self,
                                name: UIWindow.keyboardWillShowNotification,
                                object: nil)
        notifier.removeObserver(self,
                                name: UIWindow.keyboardWillHideNotification,
                                object: nil)

    }
    
    func getConstraints(view: UIView) -> [NSLayoutConstraint]
    {
        return view.constraints + view.subviews.flatMap({ subview in
            getConstraints(view: subview)
        })
    }
    
    @objc
    func keyboardWillShowNotification(_ notification: NSNotification?)
    {
        for constraint in keyboardConstraints {
            constraint.isActive = true
        }
    }
    
    @objc
    func keyboardWillHideNotification(_ notification: NSNotification?)
    {
        for constraint in keyboardConstraints {
            constraint.isActive = false
        }
    }

    @IBAction func captureSymbolImage(_ sender: Any)
    {
        let pickerController = UIImagePickerController()
        pickerController.delegate = self
        pickerController.sourceType = .camera
        pickerController.allowsEditing = false
        pickerController.cameraCaptureMode = .photo
        pickerController.cameraDevice = .rear
        self.present(pickerController, animated: true)
    }
    
    @IBAction func setNilSymbolImage(_ sender: Any)
    {
        guard let nav = navigationController as? ScannerNavigationController else { return }
        nav.setRecycleLogo(recycleLogo: nil)

        performSegue(withIdentifier: "on_complete", sender: self)
    }
    
    @IBAction func setNilRecyclingType(_ sender: Any)
    {
        guard let nav = navigationController as? ScannerNavigationController else { return }
        nav.setRecycleType(recycleType: nil)
        
        performSegue(withIdentifier: "on_complete", sender: self)
    }
    
    @IBAction func didTouchBackground(_ sender: Any)
    {
        self.view.endEditing(false)
    }
    
    @IBAction func updateRecyclingType(_ sender: Any)
    {
        guard let field = plasticTypeTextField else { return }
        
        let plasticType = field.text ?? ""
        
        guard let nav = navigationController as? ScannerNavigationController else { return }
        nav.setRecycleType(recycleType: plasticType)
        
        performSegue(withIdentifier: "on_complete", sender: self)
    }
    
    @IBAction func recyclingCodeChanged(_ sender: Any)
    {
        print("Changed!")
        guard let field = plasticTypeTextField else { return }
        guard let button = continueButton else { return }

        button.isEnabled = (field.text?.count ?? 0) > 0
    }
    
    func imagePickerController(_ controller: UIImagePickerController, didFinishPickingMediaWithInfo: [UIImagePickerController.InfoKey : Any])
    {
        controller.dismiss(animated: true)
        let image = didFinishPickingMediaWithInfo[UIImagePickerController.InfoKey.originalImage] as! UIImage

        guard let nav = navigationController as? ScannerNavigationController else { return }
        nav.setRecycleLogo(recycleLogo: image)

        performSegue(withIdentifier: "on_complete", sender: self)
    }
    
    func imagePickerControllerDidCancel(_ controller: UIImagePickerController)
    {
        controller.dismiss(animated: true)
    }
    
}
