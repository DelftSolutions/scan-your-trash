//
//  StylableLabel.swift
//  TrashScan
//
//  Created by Max Maton on 23/07/2025.
//

import UIKit

class ScalableButton: UIButton {
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        
        if let titleLabel = titleLabel {
            titleLabel.font = UIFontMetrics.default.scaledFont(for: titleLabel.font)
            titleLabel.adjustsFontForContentSizeCategory = true
        }
        
        registerForTraitChanges([UITraitUserInterfaceStyle.self], handler: { (self: Self, previousTraitCollection: UITraitCollection) in
            if let titleLabel = self.titleLabel {
                titleLabel.font = UIFontMetrics.default.scaledFont(for: titleLabel.font)
                titleLabel.adjustsFontForContentSizeCategory = true
            }
        })
    }
}
