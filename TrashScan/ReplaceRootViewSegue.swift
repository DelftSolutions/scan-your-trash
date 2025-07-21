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
        
        UIView.transition(with: window, duration: 0.6, options: [.transitionCrossDissolve], animations: {
            let curState = UIView.areAnimationsEnabled
            UIView.setAnimationsEnabled(false)
            window.rootViewController = self.destination
            UIView.setAnimationsEnabled(curState)
        })
    }
}
