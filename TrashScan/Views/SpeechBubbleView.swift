//
//  SpeechBubbleView.swift
//  TrashScan
//
//  Created by Max Maton on 25/07/2025.
//

import UIKit

class SpeechBubbleView : UIView {
    let bubbleSlice: UIImage!
    let bubbleTail: UIImage!
    
    @IBInspectable
    var tailPosition: Float = 0.5
    
    required init?(coder: NSCoder) {
        bubbleSlice = UIImage(named: "SpeechBody")
        bubbleTail = UIImage(named: "SpeechTail")
        
        super.init(coder: coder)
        
        let capInsets = bubbleSlice.capInsets
        directionalLayoutMargins = .init(top: capInsets.top + directionalLayoutMargins.top, leading: capInsets.left + directionalLayoutMargins.leading, bottom: capInsets.bottom + directionalLayoutMargins.bottom, trailing: capInsets.right + directionalLayoutMargins.trailing)
        backgroundColor = UIColor.clear
        
        let bodyImage = UIImageView(image: bubbleSlice)
        bodyImage.frame = bounds
        bodyImage.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        insertSubview(bodyImage, at: 0)
        
        let tailImage = UIImageView(image: bubbleTail)
        tailImage.frame = CGRect(x: bounds.minX + CGFloat(tailPosition) * bounds.width, y: bounds.height - tailImage.bounds.height, width: tailImage.bounds.width, height: tailImage.bounds.height)
        tailImage.autoresizingMask = [.flexibleTopMargin, .flexibleLeftMargin]
        insertSubview(tailImage, at: 1)
    }
}
