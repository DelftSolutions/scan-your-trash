//
//  RecyclingCodeView.swift
//  TrashScan
//
//  Created by Max Maton on 23/07/2025.
//

import UIKit

#Preview("Square", traits: .fixedLayout(width: 512, height: 512)) {
    return RecyclingCodeView()
}
#Preview("Fit", traits: .sizeThatFitsLayout) {
    return RecyclingCodeView()
}
#Preview("High", traits: .fixedLayout(width: 512, height: 256)) {
    return RecyclingCodeView()
}
#Preview("Wide", traits: .fixedLayout(width: 256, height: 512)) {
    return RecyclingCodeView()
}

@IBDesignable class RecyclingCodeView : UIView
{
    @IBInspectable var recyclingIdentifier: String = "AIR"
    {
        didSet {
            updateAccessibilityLabel()
        }
    }
    @IBInspectable var recyclingCode: String = "42"
    {
        didSet {
            updateAccessibilityLabel()
        }
    }

    var recyclingLogo: UIImage!
    var recyclingCodeFont: UIFont?
    var recyclingIdentifierFont: UIFont?

    override init(frame: CGRect)
    {
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder aDecoder: NSCoder)
    {
        super.init(coder: aDecoder)
        commonInit()
    }
    
    func getRecyclingCodeFont(size: CGFloat) -> UIFont
    {
        if recyclingCodeFont == nil || recyclingCodeFont!.pointSize != size {
            
            recyclingCodeFont = UIFont(name: "Helvetica Bold", size: size)
        }
        return recyclingCodeFont!
    }
    
    func getRecyclingIdentifierFont(size: CGFloat) -> UIFont
    {
        if recyclingIdentifierFont == nil || recyclingIdentifierFont!.pointSize != size {
            
            recyclingIdentifierFont = UIFont(name: "Helvetica Bold", size: size)
        }
        return recyclingIdentifierFont!
    }

    override func awakeFromNib()
    {
        super.awakeFromNib()
        commonInit()
    }

    func commonInit()
    {
        recyclingLogo = UIImage(named: "RecyclingCodeExample") ?? UIImage(systemName: "clear")
        isAccessibilityElement = true
        updateAccessibilityLabel()
    }
    
    func updateAccessibilityLabel() {
        if recyclingIdentifier == "" && recyclingCode == "" {
            accessibilityLabel = NSLocalizedString("Empty recycling logo", comment: "")
        } else {
            if recyclingIdentifier != "" && recyclingCode != "" {
                let accessibilityTemplate = NSLocalizedString("Recycling code with number %@ and identifier %@", comment: "")
                
                accessibilityLabel = String(format: accessibilityTemplate, recyclingCode, recyclingIdentifier)
            } else if recyclingIdentifier != "" {
                let accessibilityTemplate = NSLocalizedString("Recycling code with identifier %@", comment: "")
                accessibilityLabel = String(format: accessibilityTemplate, recyclingIdentifier)
            } else {
                let accessibilityTemplate = NSLocalizedString("Recycling code with number %@", comment: "")
                accessibilityLabel = String(format: accessibilityTemplate, recyclingCode)
            }
        }
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let scale = min(size.width, size.height)
        return CGSize(width: scale, height: scale)
    }
    
    override var intrinsicContentSize: CGSize {
        return sizeThatFits(.init(width: 128, height: 128))
    }
    
    override func draw(_ rect: CGRect)
    {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        
        if let bgColor = backgroundColor {
            bgColor.setFill()
        } else {
            UIColor.clear.setFill()
        }
        context.fill(rect)

        let scale = min(rect.width, rect.height)
        let offsetX = (rect.width - scale) / 2
        let offsetY = (rect.height - scale) / 2
        
        let centerRect = CGRect(x: offsetX, y: offsetY, width: scale, height: scale)

        UIColor.label.setFill()
        recyclingLogo
            .withRenderingMode(.alwaysTemplate)
            .draw(in: centerRect)
        let identifierScale = 0.2
        let codeScale = 0.2
        
        let identifierFont = getRecyclingIdentifierFont(size: round(scale * identifierScale))
        let codeFont = getRecyclingCodeFont(size: round(scale * codeScale))
        
        let centeredStyle = NSMutableParagraphStyle()
        centeredStyle.alignment = .center
        
        let identifierAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.label,
            .paragraphStyle: centeredStyle,
            .font: identifierFont
        ]
        let identifierRect = CGRect(x: offsetX, y: offsetY + scale * 0.79, width: scale, height: scale * identifierScale)
        recyclingIdentifier.draw(with: identifierRect, options: .usesLineFragmentOrigin, attributes: identifierAttributes, context: nil)
        
        let codeAttributes: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.label,
            .paragraphStyle: centeredStyle,
            .font: codeFont
        ]
        let codeRect = CGRect(x: offsetX, y: offsetY + scale * 0.37, width: scale, height: scale * codeScale)
        recyclingCode.draw(with: codeRect, options: .usesLineFragmentOrigin, attributes: codeAttributes, context: nil)

    }
}
