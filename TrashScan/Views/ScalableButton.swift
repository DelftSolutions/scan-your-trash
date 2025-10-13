//
//  StylableLabel.swift
//  TrashScan
//
//  Created by Max Maton on 23/07/2025.
//

import UIKit

class ScalableButton: UIButton {
    
    var originalFont: UIFont!
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        
        if let label = titleLabel {
            originalFont = label.font
            label.font = UIFontMetrics.default.scaledFont(for: originalFont)
        }
        
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self], handler: { (self_something: Self, previousTraitCollection: UITraitCollection) in
            let newFont = UIFontMetrics.default.scaledFont(for: self.originalFont)
            if let label = self.titleLabel {
                label.font = newFont
            }
        })
    }
    
    override func updateConfiguration() {
        imageView?.tintAdjustmentMode = .normal
    }
    
    override func didMoveToSuperview() {
        if let label = titleLabel {
            
            let height = NSLayoutConstraint(item: self,
                                            attribute: .height,
                                            relatedBy: .greaterThanOrEqual,
                                            toItem: label,
                                            attribute: .height,
                                            multiplier: 1,
                                            constant: 0)
            height.priority = .defaultLow
            self.addConstraint(height)
        }
    }
}
