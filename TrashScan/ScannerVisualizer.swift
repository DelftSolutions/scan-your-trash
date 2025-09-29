//
//  ScannerVisualizer.swift
//  TrashScan
//
//  Created by Max Maton on 23/05/2025.
//

import Foundation
import Metal
import MetalKit
import ARKit

// The max number of command buffers in flight
let kMaxBuffersInFlight: Int = 3

// The max number anchors our uniform buffer will hold
let kMaxAnchorInstanceCount: Int = 64

// The 16 byte aligned size of our uniform structures
let kAlignedSharedUniformsSize: Int = (MemoryLayout<SharedUniforms>.size & ~0xFF) + 0x100

// Vertex data for an image plane
let kImagePlaneVertexData: [Float] = [
    -1.0, -1.0,  0.0, 1.0,
    1.0, -1.0,  1.0, 1.0,
    -1.0,  1.0,  0.0, 0.0,
    1.0,  1.0,  1.0, 0.0,
]

// This has a memory leak of about 50mb each time it's created
// I'm not sure how to prevent it. Seems to be due to IOSurfaces leaking
// Likely the `view.currentDrawable`.
class ScannerVisualizer : NSObject, MTKViewDelegate {
    
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        if (view.device != nil)
        {
            if (device == nil || !device!.isEqual(view.device))
            {
                self.view = view
                device = view.device;
                
                loadMetal()
            }
        }
    }
    
    func draw(in view: MTKView) {
        if (view.device == nil)
        {
            return
        }
        
        if (device == nil)
        {
            self.view = view
            device = view.device;
                
            loadMetal()
        }
        
        update()
    }
    
    let inFlightSemaphore = DispatchSemaphore(value: kMaxBuffersInFlight)
    
    // Metal objects
    var device: MTLDevice! = nil
    var view: MTKView! = nil
    var session: ARSession? = nil
    var commandQueue: MTLCommandQueue!
    var sharedUniformBuffer: MTLBuffer!
    var imagePlaneVertexBuffer: MTLBuffer!
    var capturedImagePipelineState: MTLRenderPipelineState!
    var capturedImageDepthState: MTLDepthStencilState!
    var capturedImageTextureY: CVMetalTexture?
    var capturedImageTextureCbCr: CVMetalTexture?
    var trackingPosition: SIMD4<Float>? = nil
    var trackingDisplayPosition: SIMD4<Float>? = nil
    let trackingStiffness = Float(0.2)
    var lastObjectSaliency: VNSaliencyImageObservation? = nil
    var isRecording: Bool = false
    var canRecord: Bool = false
    var recordingCurrentTween = 0.0
    var saliencyBestRect: CGRect? = nil
    var salienceSmoothRect: CGRect! = nil
    var recordingPercentage: Float = 0.0
    #if targetEnvironment(simulator)
    var fallbackImage: UIImage? = nil
    #endif
    
    
    var debugPoint: CGPoint? = nil
    
    weak var recordButton: UIView?

    // Captured image texture cache
    var capturedImageTextureCache: CVMetalTextureCache!
    
    // Used to determine _uniformBufferStride each frame.
    //   This is the current frame number modulo kMaxBuffersInFlight
    var uniformBufferIndex: Int = 0
    
    // Offset within _sharedUniformBuffer to set for the current frame
    var sharedUniformBufferOffset: Int = 0
    
    // Addresses to write shared uniforms to each frame
    var sharedUniformBufferAddress: UnsafeMutableRawPointer!
    
    // Flag for viewport size changes
    var viewportSizeDidChange: Bool = true
    
    func releaseMemory()
    {
        device = nil
        session = nil
        commandQueue = nil
        capturedImageTextureCache = nil
        lastObjectSaliency = nil
    }
    
    func update() {
        // Wait to ensure only kMaxBuffersInFlight are getting processed by any stage in the Metal
        //   pipeline (App, Metal, Drivers, GPU, etc)
        let _ = inFlightSemaphore.wait(timeout: DispatchTime.distantFuture)
        
        // Create a new command buffer for each renderpass to the current drawable
        if let commandBuffer = commandQueue.makeCommandBuffer() {
            commandBuffer.label = "DrawCameraView"
            
            
            // Add completion handler which signal _inFlightSemaphore when Metal and the GPU has fully
            //   finished processing the commands we're encoding this frame.  This indicates when the
            //   dynamic buffers, that we're writing to this frame, will no longer be needed by Metal
            //   and the GPU.
            // Retain our CVMetalTextures for the duration of the rendering cycle. The MTLTextures
            //   we use from the CVMetalTextures are not valid unless their parent CVMetalTextures
            //   are retained. Since we may release our CVMetalTexture ivars during the rendering
            //   cycle, we must retain them separately here.
            var textures = [capturedImageTextureY, capturedImageTextureCbCr]
            commandBuffer.addCompletedHandler{ [weak self] commandBuffer in
                if let strongSelf = self {
                    strongSelf.inFlightSemaphore.signal()
                }
                textures.removeAll()
            }
            
            updateBufferStates()
            updateGameState()
            
            if let renderPassDescriptor = view.currentRenderPassDescriptor, let currentDrawable = view.currentDrawable, let renderEncoder = commandBuffer.makeRenderCommandEncoder(descriptor: renderPassDescriptor) {
                
                renderEncoder.label = "ScannerVisualizer"
                
                drawCapturedImage(renderEncoder: renderEncoder)
                
                // We're done encoding commands
                renderEncoder.endEncoding()
                
                // Schedule a present once the framebuffer is complete using the current drawable
                commandBuffer.present(currentDrawable)
            }
            
            // Finalize rendering here & push the command buffer to the GPU
            commandBuffer.commit()
        }
    }
    
    // MARK: - Private
    
    func loadMetal() {
        // Create and load our basic Metal state objects
        
        // Set the default formats needed to render
        view.depthStencilPixelFormat = .depth32Float_stencil8
        view.colorPixelFormat = .bgra8Unorm
        view.sampleCount = 1
        
        // Calculate our uniform buffer sizes. We allocate kMaxBuffersInFlight instances for uniform
        //   storage in a single buffer. This allows us to update uniforms in a ring (i.e. triple
        //   buffer the uniforms) so that the GPU reads from one slot in the ring wil the CPU writes
        //   to another. Anchor uniforms should be specified with a max instance count for instancing.
        //   Also uniform storage must be aligned (to 256 bytes) to meet the requirements to be an
        //   argument in the constant address space of our shading functions.
        let sharedUniformBufferSize = kAlignedSharedUniformsSize * kMaxBuffersInFlight
        
        // Create and allocate our uniform buffer objects. Indicate shared storage so that both the
        //   CPU can access the buffer
        sharedUniformBuffer = device.makeBuffer(length: sharedUniformBufferSize, options: .storageModeShared)
        sharedUniformBuffer.label = "SharedUniformBuffer"
        
        // Create a vertex buffer with our image plane vertex data.
        let imagePlaneVertexDataCount = kImagePlaneVertexData.count * MemoryLayout<Float>.size
        imagePlaneVertexBuffer = device!.makeBuffer(bytes: kImagePlaneVertexData, length: imagePlaneVertexDataCount, options: [])
        imagePlaneVertexBuffer.label = "ImagePlaneVertexBuffer"
        
        // Load all the shader files with a metal file extension in the project
        let defaultLibrary = device!.makeDefaultLibrary()!
        
        let capturedImageVertexFunction = defaultLibrary.makeFunction(name: "capturedImageVertexTransform")!
        let capturedImageFragmentFunction = defaultLibrary.makeFunction(name: "capturedImageFragmentShader")!
        
        // Create a vertex descriptor for our image plane vertex buffer
        let imagePlaneVertexDescriptor = MTLVertexDescriptor()
        
        // Positions.
        imagePlaneVertexDescriptor.attributes[0].format = .float2
        imagePlaneVertexDescriptor.attributes[0].offset = 0
        imagePlaneVertexDescriptor.attributes[0].bufferIndex = Int(kBufferIndexMeshPositions.rawValue)
        
        // Texture coordinates.
        imagePlaneVertexDescriptor.attributes[1].format = .float2
        imagePlaneVertexDescriptor.attributes[1].offset = 8
        imagePlaneVertexDescriptor.attributes[1].bufferIndex = Int(kBufferIndexMeshPositions.rawValue)
        
        // Buffer Layout
        imagePlaneVertexDescriptor.layouts[0].stride = 16
        imagePlaneVertexDescriptor.layouts[0].stepRate = 1
        imagePlaneVertexDescriptor.layouts[0].stepFunction = .perVertex
        
        // Create a pipeline state for rendering the captured image
        let capturedImagePipelineStateDescriptor = MTLRenderPipelineDescriptor()
        capturedImagePipelineStateDescriptor.label = "MyCapturedImagePipeline"
        capturedImagePipelineStateDescriptor.rasterSampleCount = view.sampleCount
        capturedImagePipelineStateDescriptor.vertexFunction = capturedImageVertexFunction
        capturedImagePipelineStateDescriptor.fragmentFunction = capturedImageFragmentFunction
        capturedImagePipelineStateDescriptor.vertexDescriptor = imagePlaneVertexDescriptor
        capturedImagePipelineStateDescriptor.colorAttachments[0].pixelFormat = view.colorPixelFormat
        capturedImagePipelineStateDescriptor.depthAttachmentPixelFormat = view.depthStencilPixelFormat
        capturedImagePipelineStateDescriptor.stencilAttachmentPixelFormat = view.depthStencilPixelFormat
        
        do {
            try capturedImagePipelineState = device!.makeRenderPipelineState(descriptor: capturedImagePipelineStateDescriptor)
        } catch let error {
            print("Failed to created captured image pipeline state, error \(error)")
        }
        
        let capturedImageDepthStateDescriptor = MTLDepthStencilDescriptor()
        capturedImageDepthStateDescriptor.depthCompareFunction = .always
        capturedImageDepthStateDescriptor.isDepthWriteEnabled = false
        capturedImageDepthState = device!.makeDepthStencilState(descriptor: capturedImageDepthStateDescriptor)
        
        // Create captured image texture cache
        var textureCache: CVMetalTextureCache?
        CVMetalTextureCacheCreate(nil, nil, device!, nil, &textureCache)
        capturedImageTextureCache = textureCache
        
        // Create the command queue
        commandQueue = device!.makeCommandQueue()
    }
    
    func updateBufferStates() {
        // Update the location(s) to which we'll write to in our dynamically changing Metal buffers for
        //   the current frame (i.e. update our slot in the ring buffer used for the current frame)
        
        uniformBufferIndex = (uniformBufferIndex + 1) % kMaxBuffersInFlight
        
        sharedUniformBufferOffset = kAlignedSharedUniformsSize * uniformBufferIndex
        
        sharedUniformBufferAddress = sharedUniformBuffer.contents().advanced(by: sharedUniformBufferOffset)
    }
    
    func updateGameState() {
        #if targetEnvironment(simulator)
        let uniforms = sharedUniformBufferAddress.assumingMemoryBound(to: SharedUniforms.self)
        
        uniforms.pointee.viewportSize = vector2(Float(view.bounds.width), Float(view.bounds.height))
        uniforms.pointee.viewportOffset = vector2(Float(view.frame.minX), Float(view.frame.minY));
        
        uniforms.pointee.cameraSize = vector2(Float(2160), Float(3840))
        
        uniforms.pointee.saliencySize = vector2(Float(0), Float(0))
        
        uniforms.pointee.isRecording = isRecording ? 1 : 0
        uniforms.pointee.hasAnchor = 0;
        uniforms.pointee.anchorPosition = vector3(0.0, 0.0, 0.0);
        trackingDisplayPosition = nil
        
        uniforms.pointee.hasRect = 0;
        uniforms.pointee.rectMins = vector2(0.0, 0.0);
        uniforms.pointee.rectMaxs = vector2(0.0, 0.0);
        
        uniforms.pointee.recordingPercentage = recordingPercentage
        uniforms.pointee.canRecord = canRecord ? 1 : 0
        
        uniforms.pointee.debugPoint = vector2(-1, -1);
        
        if let recordButton = recordButton {
            uniforms.pointee.recordButtonRadius = Float(min(recordButton.bounds.width, recordButton.bounds.height)) / 2.0;
            uniforms.pointee.recordButtonCenter = vector2(Float(recordButton.frame.midX), Float(recordButton.frame.midY));
        } else {
            uniforms.pointee.recordButtonRadius = -1;
            uniforms.pointee.recordButtonCenter = vector2(0.0, 0.0);
        }
        
        let speed = 0.1;
        if isRecording {
            recordingCurrentTween += speed
            if recordingCurrentTween > 1 { recordingCurrentTween = 1.0 }
        } else {
            recordingCurrentTween -= speed
            if recordingCurrentTween < 0 { recordingCurrentTween = 0.0 }
        }
        uniforms.pointee.recordingTweenProgress = Float(recordingCurrentTween)
        
        let vertexData = imagePlaneVertexBuffer.contents().assumingMemoryBound(to: Float.self)
        for index in 0...3 {
            let textureCoordIndex = 4 * index + 2
            let textureCoord = CGPoint(x: CGFloat(kImagePlaneVertexData[textureCoordIndex]), y: CGFloat(kImagePlaneVertexData[textureCoordIndex + 1]))
            vertexData[textureCoordIndex] = Float(textureCoord.x)
            vertexData[textureCoordIndex + 1] = Float(textureCoord.y)
        }
        #endif

        guard let currentFrame = session?.currentFrame else {
            return
        }
        
        updateSharedUniforms(frame: currentFrame)
        updateCapturedImageTextures(frame: currentFrame)
        
        if viewportSizeDidChange {
            viewportSizeDidChange = false
            
            updateImagePlane(frame: currentFrame)
        }
    }
    
    func updateSharedUniforms(frame: ARFrame) {
        // Update the shared uniforms of the frame
        
        let uniforms = sharedUniformBufferAddress.assumingMemoryBound(to: SharedUniforms.self)
        
        let viewMatrix = frame.camera.viewMatrix(for: .portrait)
        let projectionMatrix = frame.camera.projectionMatrix(for: .portrait, viewportSize: view.bounds.size, zNear: 0.001, zFar: 1000)
        
        uniforms.pointee.viewportSize = vector2(Float(view.bounds.width), Float(view.bounds.height))
        uniforms.pointee.viewportOffset = vector2(Float(view.frame.minX), Float(view.frame.minY));
        uniforms.pointee.cameraSize = vector2(Float(frame.camera.imageResolution.height), Float(frame.camera.imageResolution.width))
        
        if let saliency = lastObjectSaliency {
            uniforms.pointee.saliencySize = vector2(Float(CVPixelBufferGetWidth(saliency.pixelBuffer)), Float(CVPixelBufferGetHeight(saliency.pixelBuffer)))
        } else {
            uniforms.pointee.saliencySize = vector2(Float(0), Float(0))
        }
        
        uniforms.pointee.isRecording = isRecording ? 1 : 0
        if let worldPosition = trackingPosition {
            if trackingDisplayPosition == nil {
                trackingDisplayPosition = worldPosition
            } else {
                trackingDisplayPosition = worldPosition * trackingStiffness + trackingDisplayPosition! * (1.0 - trackingStiffness)
            }
            
            uniforms.pointee.hasAnchor = 1;
            let unprojectedScreenCoord = matrix_multiply(viewMatrix, trackingDisplayPosition!)
            let projectedScreencoord = matrix_multiply(projectionMatrix, unprojectedScreenCoord)
            let screenCoord = vector3(projectedScreencoord.x / projectedScreencoord.w, projectedScreencoord.y / projectedScreencoord.w, projectedScreencoord.z)
            uniforms.pointee.anchorPosition = screenCoord
        } else {
            uniforms.pointee.hasAnchor = 0;
            uniforms.pointee.anchorPosition = vector3(0.0, 0.0, 0.0);
            trackingDisplayPosition = nil
        }
        
        if let rect = saliencyBestRect {
            uniforms.pointee.hasRect = 1;
            if (salienceSmoothRect == nil)
            {
                salienceSmoothRect = rect
            }
            let retention = 0.95;
            let newMinX = retention * salienceSmoothRect.minX + (1.0 - retention) * rect.minX;
            let newMinY = retention * salienceSmoothRect.minY + (1.0 - retention) * rect.minY;
            let newMaxX = retention * salienceSmoothRect.maxX + (1.0 - retention) * rect.maxX;
            let newMaxY = retention * salienceSmoothRect.maxY + (1.0 - retention) * rect.maxY;
            salienceSmoothRect = CGRect(x: newMinX, y: newMinY, width: newMaxX - newMinX, height: newMaxY - newMinY);
            
            uniforms.pointee.rectMins = vector2(Float(salienceSmoothRect.minX), Float(salienceSmoothRect.minY));
            uniforms.pointee.rectMaxs = vector2(Float(salienceSmoothRect.maxX), Float(salienceSmoothRect.maxY));
        } else {
            uniforms.pointee.hasRect = 0;
            uniforms.pointee.rectMins = vector2(0.0, 0.0);
            uniforms.pointee.rectMaxs = vector2(0.0, 0.0);
        }
        
        uniforms.pointee.recordingPercentage = recordingPercentage
        uniforms.pointee.canRecord = canRecord ? 1 : 0
        
        if let debugPoint = debugPoint {
            uniforms.pointee.debugPoint = vector2(Float(1.0 - debugPoint.y), Float(1.0 - debugPoint.x))
        } else {
            uniforms.pointee.debugPoint = vector2(-1, -1);
        }
        
        if let recordButton = recordButton {
            uniforms.pointee.recordButtonRadius = Float(min(recordButton.bounds.width, recordButton.bounds.height)) / 2.0;
            uniforms.pointee.recordButtonCenter = vector2(Float(recordButton.frame.midX), Float(recordButton.frame.midY));
        } else {
            uniforms.pointee.recordButtonRadius = -1;
            uniforms.pointee.recordButtonCenter = vector2(0.0, 0.0);
        }
        
        let speed = 0.1;
        if isRecording {
            recordingCurrentTween += speed
            if recordingCurrentTween > 1 { recordingCurrentTween = 1.0 }
        } else {
            recordingCurrentTween -= speed
            if recordingCurrentTween < 0 { recordingCurrentTween = 0.0 }
        }
        uniforms.pointee.recordingTweenProgress = Float(recordingCurrentTween)
    }
    
    func updateCapturedImageTextures(frame: ARFrame) {
        // Create two textures (Y and CbCr) from the provided frame's captured image
        let pixelBuffer = frame.capturedImage
        
        if (CVPixelBufferGetPlaneCount(pixelBuffer) < 2) {
            return
        }
        
        capturedImageTextureY = createTexture(fromPixelBuffer: pixelBuffer, pixelFormat:.r8Unorm, planeIndex:0)
        capturedImageTextureCbCr = createTexture(fromPixelBuffer: pixelBuffer, pixelFormat:.rg8Unorm, planeIndex:1)
    }
    
    func createTexture(fromPixelBuffer pixelBuffer: CVPixelBuffer, pixelFormat: MTLPixelFormat, planeIndex: Int) -> CVMetalTexture? {
        let width = CVPixelBufferGetWidthOfPlane(pixelBuffer, planeIndex)
        let height = CVPixelBufferGetHeightOfPlane(pixelBuffer, planeIndex)
        
        var texture: CVMetalTexture? = nil
        let status = CVMetalTextureCacheCreateTextureFromImage(nil, capturedImageTextureCache, pixelBuffer, nil, pixelFormat, width, height, planeIndex, &texture)
        
        if status != kCVReturnSuccess {
            texture = nil
        }
        
        return texture
    }
    
    func updateImagePlane(frame: ARFrame) {
        let vertexData = imagePlaneVertexBuffer.contents().assumingMemoryBound(to: Float.self)
        for index in 0...3 {
            let textureCoordIndex = 4 * index + 2
            let textureCoord = CGPoint(x: CGFloat(kImagePlaneVertexData[textureCoordIndex]), y: CGFloat(kImagePlaneVertexData[textureCoordIndex + 1]))
            vertexData[textureCoordIndex] = Float(textureCoord.x)
            vertexData[textureCoordIndex + 1] = Float(textureCoord.y)
        }
    }
    
    func drawCapturedImage(renderEncoder: MTLRenderCommandEncoder) {
        #if targetEnvironment(simulator)
        guard let bg = fallbackImage else { return }
        
        if capturedImageTextureY == nil || capturedImageTextureCbCr == nil {
            guard let cgImage = bg.cgImage else { return }
            
            var pixelBuffer: CVPixelBuffer?
            let attrs: [CFString: Any] = [
                kCVPixelBufferCGImageCompatibilityKey: true,
                kCVPixelBufferCGBitmapContextCompatibilityKey: true,
                kCVPixelBufferIOSurfacePropertiesKey: [:]
            ]
            let status = CVPixelBufferCreate(kCFAllocatorDefault,
                                             cgImage.width,
                                             cgImage.height,
                                             kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
                                             attrs as CFDictionary,
                                             &pixelBuffer)
            guard status == kCVReturnSuccess, let pixelBuffer = pixelBuffer else {
                return
            }
            
            CVPixelBufferLockBaseAddress(pixelBuffer, .readOnly)

            let ciContext = CIContext()
            let ciImage = CIImage(cgImage: cgImage)
            ciContext.render(ciImage, to: pixelBuffer)

            CVPixelBufferUnlockBaseAddress(pixelBuffer, .readOnly)

            var yTextureRef: CVMetalTexture?
            CVMetalTextureCacheCreateTextureFromImage(nil,
                                                      capturedImageTextureCache,
                                                      pixelBuffer,
                                                      nil,
                                                      .r8Unorm,
                                                      CVPixelBufferGetWidthOfPlane(pixelBuffer, 0),
                                                      CVPixelBufferGetHeightOfPlane(pixelBuffer, 0),
                                                      0,
                                                      &yTextureRef)

            if let yTextureRef = yTextureRef {
                capturedImageTextureY = yTextureRef
            }

            // CbCr plane (interleaved)
            var cbcrTextureRef: CVMetalTexture?
            CVMetalTextureCacheCreateTextureFromImage(nil,
                                                      capturedImageTextureCache,
                                                      pixelBuffer,
                                                      nil,
                                                      .rg8Unorm,
                                                      CVPixelBufferGetWidthOfPlane(pixelBuffer, 1),
                                                      CVPixelBufferGetHeightOfPlane(pixelBuffer, 1),
                                                      1,
                                                      &cbcrTextureRef)

            if let cbcrTextureRef = cbcrTextureRef {
                capturedImageTextureCbCr = cbcrTextureRef
            }
        }
        #endif
        
        guard let textureY = capturedImageTextureY, let textureCbCr = capturedImageTextureCbCr else {
            return
        }
        
        // Push a debug group allowing us to identify render commands in the GPU Frame Capture tool
        renderEncoder.pushDebugGroup("DrawCapturedImage")
        
        // Set render command encoder state
        renderEncoder.setCullMode(.none)
        renderEncoder.setRenderPipelineState(capturedImagePipelineState)
        renderEncoder.setDepthStencilState(capturedImageDepthState)
        
        // Set mesh's vertex buffers
        renderEncoder.setVertexBuffer(imagePlaneVertexBuffer, offset: 0, index: Int(kBufferIndexMeshPositions.rawValue))
        
        // Set any textures read/sampled from our render pipeline
        renderEncoder.setFragmentTexture(CVMetalTextureGetTexture(textureY), index: Int(kTextureIndexY.rawValue))
        renderEncoder.setFragmentTexture(CVMetalTextureGetTexture(textureCbCr), index: Int(kTextureIndexCbCr.rawValue))
        if let saliency = lastObjectSaliency {
            
            let texture = createTexture(fromPixelBuffer: saliency.pixelBuffer, pixelFormat: .r32Float, planeIndex: 0)
            
            renderEncoder.setFragmentTexture(CVMetalTextureGetTexture(texture!), index: Int(kTextureIndexSaliency.rawValue))
        } else {
            renderEncoder.setFragmentTexture(nil, index: Int(kTextureIndexSaliency.rawValue))
        }

        renderEncoder.setFragmentBuffer(sharedUniformBuffer, offset: sharedUniformBufferOffset, index: Int(kBufferIndexSharedUniforms.rawValue))
        renderEncoder.setVertexBuffer(sharedUniformBuffer, offset: sharedUniformBufferOffset, index: Int(kBufferIndexSharedUniforms.rawValue))
        
        // Draw each submesh of our mesh
        renderEncoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        
        renderEncoder.popDebugGroup()
    }
}
