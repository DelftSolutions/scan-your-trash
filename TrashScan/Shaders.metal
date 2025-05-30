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
} ImageColorInOut;


// Captured image vertex function
vertex ImageColorInOut capturedImageVertexTransform(ImageVertex in [[stage_in]]) {
    ImageColorInOut out;
    
    // Pass through the image vertex's position
    out.position = float4(in.position, 0.0, 1.0);
    
    // Pass through the texture coordinate
    out.texCoord = in.texCoord;
    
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
    float4 ycbcr = float4(capturedImageTextureY.sample(colorSampler, in.texCoord).r,
                          capturedImageTextureCbCr.sample(colorSampler, in.texCoord).rg, 1.0);
    
    
    float vignetteScale = 4000;
    float clearTreshold = 0.6;
    float4 vignetteColor = float4(0.1, 0.1, 0.1, 1.0);
    float dist = clamp(length(((in.texCoord * 2 - 1) + sharedUniforms.anchorPosition.yx) / sharedUniforms.viewportSize) * vignetteScale * sharedUniforms.anchorPosition.z, 0.0f, 1.0f);
    
    float vignette = 0;
    if (sharedUniforms.anchorPosition.z > 0)
    {
        vignette = clamp((dist - clearTreshold) / (1 - clearTreshold), 0.0f, 0.9f);
    }
    
    float4 result = ycbcrToRGBTransform * ycbcr;
    
    if (sharedUniforms.hasRect == 1 && sharedUniforms.isRecording == 0)
    {
        if (is_null_texture(capturedSaliency))
            return ycbcrToRGBTransform * ycbcr;
        
        float2 sampleOffset = 0.01 * min(sharedUniforms.viewportSize.x, sharedUniforms.viewportSize.y) / sharedUniforms.viewportSize;
        if (in.texCoord.x >= sharedUniforms.rectMins.x && in.texCoord.x <= sharedUniforms.rectMaxs.x)
        {
            if (in.texCoord.y >= sharedUniforms.rectMins.y && in.texCoord.y <= sharedUniforms.rectMaxs.y)
            {
                float saliencyMid = capturedSaliency.sample(colorSampler, in.texCoord).x;
                float saliencyTop = capturedSaliency.sample(colorSampler, in.texCoord - float2(0, sampleOffset.y)).x;
                float saliencyLeft = capturedSaliency.sample(colorSampler, in.texCoord - float2(sampleOffset.x, 0)).x;
                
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
    float2 squareCoord = 1 - abs(in.texCoord * 2 - 1);
    if (sharedUniforms.isRecording == 1 && (squareCoord.x < recordArea.x || squareCoord.y < recordArea.y))
    {
        float edgeDist = 1 - min(squareCoord.x / recordArea.x, squareCoord.y / recordArea.y);
        float recordingIntensity = 1 - pow(sharedUniforms.recordingPercentage, 8);
        float intensity = edgeDist * recordingIntensity;
        
        result = intensity * result * float4(1, 0.4, 0.4, 1) + (1 - intensity) * result;
    }
    
    return result;
}
