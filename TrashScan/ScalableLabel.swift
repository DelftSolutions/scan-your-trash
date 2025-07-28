//
//  StylableLabel.swift
//  TrashScan
//
//  Created by Max Maton on 23/07/2025.
//

import UIKit

class ScalableLabel: UILabel {
    
    var originalFont: UIFont!
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        
        originalFont = self.font
        self.font = UIFontMetrics.default.scaledFont(for: originalFont)
        self.adjustsFontForContentSizeCategory = true
        
        registerForTraitChanges([UITraitUserInterfaceStyle.self], handler: { (self: Self, previousTraitCollection: UITraitCollection) in
            self.font = UIFontMetrics.default.scaledFont(for: self.originalFont)
            self.adjustsFontForContentSizeCategory = true
        })
    }
}
