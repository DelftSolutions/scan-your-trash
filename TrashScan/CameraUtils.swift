//
//  CameraUtils.swift
//  TrashScan
//
//  Created by Max Maton on 20/05/2025.
//

import AVKit

class CameraUtils
{
    static func selectCaptureDevice() -> AVCaptureDevice?
    {
        let discoverySession = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInLiDARDepthCamera, .builtInTrueDepthCamera, .builtInTripleCamera, .builtInDualCamera],
                                                                                   mediaType: .video,
                                                                                   position: .unspecified)
        
        let desiredFOV: Float = 75.0;
        var result: AVCaptureDevice? = nil
        
        discoverySession.devices.forEach { device in
            if result == nil {
                result = device
                return
            }
            
            if result!.position != .back && device.position == .back {
                result = device
                return
            }
            
            if result!.activeDepthDataFormat == nil && device.activeDepthDataFormat != nil {
                result = device
                return
            }
            
            if device.activeDepthDataFormat != nil {
                let delta = abs(desiredFOV - device.activeDepthDataFormat!.videoFieldOfView)
                let resultDelta = abs(desiredFOV - result!.activeDepthDataFormat!.videoFieldOfView)
                
                if delta < resultDelta {
                    result = device
                    return
                }
            }
        }
        
        
        if result == nil
        {
            result = AVCaptureDevice.default(for: .video)
        }
        
        return result
    }
}
extension FourCharCode {
   func convertToString() -> String {
        let number: UInt32 = self
        let ostype = number.bigEndian // Assuming big-endian byte order
        let bytes = withUnsafeBytes(of: ostype) {
            Array($0)
        }
        let ostypeString = String(bytes: bytes, encoding: .ascii)
        return ostypeString ?? "error converting FourCharCode to String"
   }
}
