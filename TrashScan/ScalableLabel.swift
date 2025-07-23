//
//  StylableLabel.swift
//  TrashScan
//
//  Created by Max Maton on 23/07/2025.
//

import UIKit

class ScalableLabel: UILabel {
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        
        self.font = UIFontMetrics.default.scaledFont(for: self.font)
        self.adjustsFontForContentSizeCategory = true
        
        registerForTraitChanges([UITraitUserInterfaceStyle.self], handler: { (self: Self, previousTraitCollection: UITraitCollection) in
            self.font = UIFontMetrics.default.scaledFont(for: self.font)
            self.adjustsFontForContentSizeCategory = true
        })
    }
}
