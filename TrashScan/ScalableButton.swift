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
        
        if let titleLabel = titleLabel {
            originalFont = titleLabel.font
            titleLabel.font = UIFontMetrics.default.scaledFont(for: originalFont)
            titleLabel.adjustsFontForContentSizeCategory = true
        }
        
        registerForTraitChanges([UITraitUserInterfaceStyle.self], handler: { (self: Self, previousTraitCollection: UITraitCollection) in
            if let titleLabel = self.titleLabel {
                titleLabel.font = UIFontMetrics.default.scaledFont(for: self.originalFont)
                titleLabel.adjustsFontForContentSizeCategory = true
            }
        })
    }
}
