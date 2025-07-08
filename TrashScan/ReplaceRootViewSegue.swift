//
//  ReplaceRootViewSegue.swift
//  TrashScan
//
//  Created by Max Maton on 08/07/2025.
//

import UIKit

class ReplaceRootViewSegue : UIStoryboardSegue {
    
    override func perform() {
        let window = source.view.window!
        
        destination.view.frame = CGRect(x: source.view.bounds.width, y: 0, width: source.view.bounds.width, height: source.view.bounds.height)
        window.addSubview(destination.view)
        
        UIView.animate(withDuration: 0.3, animations: {
            
            self.source.view.frame = CGRect(x: -self.source.view.bounds.width, y: 0, width: self.source.view.bounds.width, height: self.source.view.bounds.height)
            self.destination.view.frame = CGRect(x: 0, y: 0, width: self.source.view.bounds.width, height: self.source.view.bounds.height)

        }) { _ in
            Task { @MainActor in
                self.source.view.removeFromSuperview()
                window.rootViewController = self.destination
            }
        }
    }
}
