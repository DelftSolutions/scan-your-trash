//
//  Shaders.metal
//  TrashScan
//
//  Created by Max Maton on 23/05/2025.
//

#include <metal_stdlib>
#include <simd/simd.h>

// Include header shared between this Metal shader code and C code executing Metal API commands
#import "ShaderTypes.h"

using namespace metal;

typedef struct {
    float2 position [[attribute(kVertexAttributePosition)]];
    float2 texCoord [[attribute(kVertexAttributeTexcoord)]];
} ImageVertex;


typedef struct {
    float4 position [[position]];
    float2 texCoord;
    float2 cameraCoord;
} ImageColorInOut;


// Captured image vertex function
vertex ImageColorInOut capturedImageVertexTransform(ImageVertex in [[stage_in]], constant SharedUniforms &sharedUniforms [[ buffer(kBufferIndexSharedUniforms) ]]) {
    ImageColorInOut out;
    
    // Pass through the image vertex's position
    out.position = float4(in.position, 0.0, 1.0);
    
    // Pass through the texture coordinate
    out.texCoord = in.texCoord * 1.2 - 0.1;
    
    float screenAspect = sharedUniforms.viewportSize.x / sharedUniforms.viewportSize.y;
    float cameraAspect = sharedUniforms.cameraSize.x / sharedUniforms.cameraSize.y;
    
    bool fit = false;
    
    float ratio = screenAspect / cameraAspect;
    float2 centered = in.texCoord * 2 - 1;
    
    if (ratio > 1)
    {
        out.cameraCoord.x = centered.x / ratio;
        out.cameraCoord.y = centered.y;
        if (!fit) {
            out.cameraCoord *= ratio;
        }
    } else {
        out.cameraCoord.x = centered.x;
        out.cameraCoord.y = centered.y * ratio;
        if (!fit) {
            out.cameraCoord /= ratio;
        }
    }
    out.cameraCoord = (out.cameraCoord + 1) / 2;
    
    return out;
}

// Captured image fragment function
fragment float4 capturedImageFragmentShader(ImageColorInOut in [[stage_in]],
                                            texture2d<float, access::sample> capturedImageTextureY [[ texture(kTextureIndexY) ]],
                                            texture2d<float, access::sample> capturedImageTextureCbCr [[ texture(kTextureIndexCbCr) ]],
                                            texture2d<float, access::sample> capturedSaliency [[ texture(kTextureIndexSaliency) ]],
                                            constant SharedUniforms &sharedUniforms [[ buffer(kBufferIndexSharedUniforms) ]]) {
    
    constexpr sampler colorSampler(mip_filter::linear,
                                   mag_filter::linear,
                                   min_filter::linear);
    
    const float4x4 ycbcrToRGBTransform = float4x4(
        float4(+1.0000f, +1.0000f, +1.0000f, +0.0000f),
        float4(+0.0000f, -0.3441f, +1.7720f, +0.0000f),
        float4(+1.4020f, -0.7141f, +0.0000f, +0.0000f),
        float4(-0.7010f, +0.5291f, -0.8860f, +1.0000f)
    );
    
    // Sample Y and CbCr textures to get the YCbCr color at the given texture coordinate
    float4 ycbcr = float4(capturedImageTextureY.sample(colorSampler, in.cameraCoord).r,
                          capturedImageTextureCbCr.sample(colorSampler, in.cameraCoord).rg, 1.0);
    
    
    float vignetteScale = 4000;
    float clearTreshold = 0.6;
    float4 vignetteColor = sharedUniforms.isRecording == 1 ? float4(0.1, 0.1, 0.1, 1.0) : float4(0.5, 0.5, 0.5, 1.0);
    float dist = clamp(length(((in.cameraCoord * 2 - 1) + sharedUniforms.anchorPosition.yx) / sharedUniforms.viewportSize) * vignetteScale * sharedUniforms.anchorPosition.z, 0.0f, 1.0f);
    
    float vignette = 0;
    if (sharedUniforms.anchorPosition.z > 0)
    {
        vignette = clamp((dist - clearTreshold) / (1 - clearTreshold), 0.0f, 0.9f);
    }
    
    float4 result = ycbcrToRGBTransform * ycbcr;
    
    if (sharedUniforms.hasRect == 1)
    {
        if (is_null_texture(capturedSaliency))
            return ycbcrToRGBTransform * ycbcr;
        
        float2 sampleOffset = 0.01 * min(sharedUniforms.viewportSize.x, sharedUniforms.viewportSize.y) / sharedUniforms.viewportSize;
        if (in.cameraCoord.x >= sharedUniforms.rectMins.x && in.cameraCoord.x <= sharedUniforms.rectMaxs.x)
        {
            if (in.cameraCoord.y >= sharedUniforms.rectMins.y && in.cameraCoord.y <= sharedUniforms.rectMaxs.y)
            {
                float saliencyMid = capturedSaliency.sample(colorSampler, in.cameraCoord).x;
                float saliencyTop = capturedSaliency.sample(colorSampler, in.cameraCoord - float2(0, sampleOffset.y)).x;
                float saliencyLeft = capturedSaliency.sample(colorSampler, in.cameraCoord - float2(sampleOffset.x, 0)).x;
                
                float delta = clamp(abs(saliencyMid - saliencyTop) + abs(saliencyMid - saliencyLeft), 0.0, 1.0);
                if (delta < 0.1) {
                    //nop
                    //result = result;
                } else {
                    result = result * float4(0.1, 1, 0.1, 1) * delta + (1 - delta) * result;
                }
            }
        }
    }
    
    result = result * (1 - vignette) + vignette * vignetteColor;
    
    float recordingSize = 0.4;
    float2 recordArea = recordingSize * min(sharedUniforms.viewportSize.x, sharedUniforms.viewportSize.y) / sharedUniforms.viewportSize.yx / 2;
    float2 squareTexCoord = 1 - abs(in.texCoord * 2 - 1);
    //float2 squareCameraCoord = 1 - abs(in.cameraCoord * 2 - 1);
    if (false && sharedUniforms.isRecording == 1 && (squareTexCoord.x < recordArea.x || squareTexCoord.y < recordArea.y))
    {
        float edgeDist = 1 - min(squareTexCoord.x / recordArea.x, squareTexCoord.y / recordArea.y);
        float recordingIntensity = 1 - pow(sharedUniforms.recordingPercentage, 8);
        float intensity = edgeDist * recordingIntensity;
        
        result = intensity * result * float4(1, 0.4, 0.4, 1) + (1 - intensity) * result;
    }
    
    if (false && sharedUniforms.debugPoint.x > -0.5)
    {
        if (length(in.cameraCoord - sharedUniforms.debugPoint) < 0.05)
        {
            result = float4(1.0, 0, 0, 1);
        }
    }
    
    //result.r = capturedSaliency.sample(colorSampler, in.cameraCoord).x;
    
    return result;
}
