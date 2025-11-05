//
//  ConveyorBeltView.swift
//  TrashScan
//
//  Created by Max Maton on 13/10/2025.
//

import UIKit

#Preview("Square", traits: .fixedLayout(width: 512, height: 512)) {
    let result = ConveyorBeltView(frame: .init(x: 0, y: 0, width: 512, height: 512))
    result.sourceImages = [
        UIImage(named: "CameraIcon"),
        UIImage(named: "CorrectIcon"),
        UIImage(named: "NetworkIcon"),
        UIImage(named: "ProcessingIcon"),
        UIImage(named: "RecyclingIconSmall"),
        UIImage(named: "WarningIcon"),
    ].compactMap { $0 }
    return result
}
#Preview("Fit", traits: .sizeThatFitsLayout) {
    let result = ConveyorBeltView(frame: .init(x: 0, y: 0, width: 512, height: 512))
    result.sourceImages = [
        UIImage(named: "CameraIcon"),
        UIImage(named: "CorrectIcon"),
        UIImage(named: "NetworkIcon"),
        UIImage(named: "ProcessingIcon"),
        UIImage(named: "RecyclingIconSmall"),
        UIImage(named: "WarningIcon"),
    ].compactMap { $0 }
    return result
}
#Preview("High", traits: .fixedLayout(width: 512, height: 256)) {
    let result = ConveyorBeltView(frame: .init(x: 0, y: 0, width: 512, height: 512))
    result.sourceImages = [
        UIImage(named: "CameraIcon"),
        UIImage(named: "CorrectIcon"),
        UIImage(named: "NetworkIcon"),
        UIImage(named: "ProcessingIcon"),
        UIImage(named: "RecyclingIconSmall"),
        UIImage(named: "WarningIcon"),
    ].compactMap { $0 }
    return result
}
#Preview("Wide", traits: .fixedLayout(width: 256, height: 512)) {
    let result = ConveyorBeltView(frame: .init(x: 0, y: 0, width: 512, height: 512))
    result.sourceImages = [
        UIImage(named: "CameraIcon"),
        UIImage(named: "CorrectIcon"),
        UIImage(named: "NetworkIcon"),
        UIImage(named: "ProcessingIcon"),
        UIImage(named: "RecyclingIconSmall"),
        UIImage(named: "WarningIcon"),
    ].compactMap { $0 }
    return result
}

class ConveyorItem {
    var image: UIImage
    var startTime: Double
    var offset: Double
    var scale: Double
    
    init(_ image: UIImage, startTime: Double, offset: Double? = nil, scale: Double? = nil) {
        self.image = image
        self.startTime = startTime
        self.offset = offset ?? Double.random(in: 0.2..<0.8)
        self.scale = scale ?? Double.random(in: 0.8..<1.2)
    }
}

@IBDesignable class ConveyorBeltView : UIView
{
    let numSegments = 11
    var frames: [UIImage]
    var time: Double = 0
    var lastFrame: UInt64
    var displayLink: CADisplayLink?
    var items: [ConveyorItem] = []
    var sourceImages: [UIImage] = []
    var nextItemGenerationTime: Double = 0
    
    @IBInspectable var speed: Double = 100
    @IBInspectable var density: Double = 100
    @IBInspectable var itemScale: Double = 100
    @IBInspectable var spawnLocked: Bool = false
    
    override init(frame: CGRect)
    {
        frames = []
        lastFrame = DispatchTime.now().uptimeNanoseconds
        super.init(frame: frame)
        commonInit()
    }

    required init?(coder aDecoder: NSCoder)
    {
        frames = []
        lastFrame = DispatchTime.now().uptimeNanoseconds
        super.init(coder: aDecoder)
        commonInit()
    }
    
    override func awakeFromNib()
    {
        super.awakeFromNib()
        commonInit()
    }

    func commonInit()
    {
        frames = [
            UIImage.init(named: "ConveyorBelt_Animation_v3_00"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_01"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_02"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_03"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_04"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_05"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_06"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_07"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_08"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_09"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_10"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_11"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_12"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_13"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_14"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_15"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_16"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_17"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_18"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_19"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_20"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_21"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_22"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_23"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_24"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_25"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_26"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_27"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_28"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_29"),
            UIImage.init(named: "ConveyorBelt_Animation_v3_30"),
        ].compactMap { $0 }
        
        isOpaque = false
        
        displayLink = CADisplayLink(target: self, selector: #selector(updateAnimation))
        displayLink?.add(to: .main, forMode: .common)
    }
    
    
    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let ratio = (frames.first?.size.width ?? 984.0) / (frames.first?.size.height ?? 1134.0)
        
        let scale = min(size.width * ratio, size.height)
        return CGSize(width: scale, height: scale * ratio)
    }
    
    override var intrinsicContentSize: CGSize {
        return sizeThatFits(.init(width: frames.first?.size.width ?? 984.0, height: frames.first?.size.height ?? 1134.0))
    }
    
    @objc func updateAnimation() {
        let newTime = DispatchTime.now().uptimeNanoseconds
        let deltaSeconds = Double(newTime - lastFrame) / 1_000_000_000
        lastFrame = newTime
        time += deltaSeconds / 1000 * speed
        
        if sourceImages.count > 0 {
            if !spawnLocked && time > nextItemGenerationTime {
                let nextImage = sourceImages.randomElement()!
                let nextItem = ConveyorItem(nextImage, startTime: time)
                items.append(nextItem)
                
                let generationDistance = 30.0 / density
                nextItemGenerationTime = time + Double.random(in: 0.5..<1.5) * generationDistance
            }
        }
        
        items.removeAll { $0.startTime + 1.0 < time }
        
        setNeedsDisplay()
    }
    
    override func draw(_ rect: CGRect)
    {
        super.draw(rect)
        
        guard let context = UIGraphicsGetCurrentContext() else { return }
        
        UIColor.clear.setFill()
        context.fill(rect)
        
        let ratio = (frames.first?.size.width ?? 984.0) / (frames.first?.size.height ?? 1134.0)
        let scale = min(rect.width * ratio, rect.height)
        let offsetX = (rect.width - scale) / 2
        let offsetY = (rect.height - scale) / 2
        
        let centerRect = CGRect(x: offsetX, y: offsetY, width: scale, height: scale)

        //UIColor.red.setFill()
        //context.fill(centerRect)
        
        let curAnimPosition = (time * 11.0).truncatingRemainder(dividingBy: 1)
        let curFrameId = Int(floor(curAnimPosition * Double(frames.count)))
        let curFrame = frames[curFrameId]
        curFrame.draw(in: centerRect)
        let conveyorTopLeft = SIMD2(0.695, 0.099)
        let conveyorTopRight = SIMD2(0.979, 0.308)
        let conveyorBottomLeft = SIMD2(0.0 ,0.629)
        let conveyorDown = conveyorBottomLeft - conveyorTopLeft
        let conveyorRight = conveyorTopRight - conveyorTopLeft
        let frameScale = SIMD2(Double(centerRect.width), Double(centerRect.height))

        for item in items {
            let progress = time - item.startTime
            let position = (conveyorTopLeft + progress * conveyorDown + item.offset * conveyorRight) * frameScale
            
            let width = Double(centerRect.width) / 600.0 * item.scale * itemScale
            let itemRect = CGRect(x: CGFloat(position.x - width / 2) + CGFloat(centerRect.minX),
                                  y: CGFloat(position.y - width / 2) + CGFloat(centerRect.minY),
                                  width: CGFloat(width),
                                  height: CGFloat(width))
            var alpha = 1.0
            if progress < 0.1 {
                alpha = progress / 0.1
            }
            if progress > 0.9 {
                alpha = 1.0 - (progress - 0.9) / 0.1
            }
            item.image.draw(in: itemRect, blendMode: .normal, alpha: alpha)
        }
    }
}
