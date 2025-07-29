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
    float2 deviceCoord;
    float2 uiCoord;
} ImageColorInOut;

// Vieport space (0,0 top left; 1,1 bottom right)
// Camera space, should be used to sample the texture
float2 viewportSpaceToCameraSpace(float2 coord, bool fit, float2 viewportSize, float2 cameraSize)
{
    float screenAspect = viewportSize.x / viewportSize.y;
    float cameraAspect = cameraSize.x / cameraSize.y;
    
    float ratio = screenAspect / cameraAspect;
    float2 rotated = float2(coord.y, 1 - coord.x);
    float2 centered = rotated * 2 - 1;
    float2 result;
    
    if (ratio > 1)
    {
        result.x = centered.x / ratio;
        result.y = centered.y;
        if (!fit) {
            result *= ratio;
        }
    } else {
        result.x = centered.x;
        result.y = centered.y * ratio;
        if (!fit) {
            result /= ratio;
        }
    }
    return (result + 1) / 2;
}

// UIPixels are 0,0 in top left, width,height in bottom right
float2 viewportSpaceToUIPixels(float2 coord, float2 viewportSize, float2 viewportOffset)
{
    return coord * viewportSize + viewportOffset;
}

// Device space ranges from -1,-1 in top left to 1,1 in bottom right
float2 viewportSpaceToDeviceSpace(float2 coord)
{
    return coord * 2 - 1;
}

// Captured image vertex function
vertex ImageColorInOut capturedImageVertexTransform(ImageVertex in [[stage_in]], constant SharedUniforms &sharedUniforms [[ buffer(kBufferIndexSharedUniforms) ]]) {
    ImageColorInOut out;
    
    // Pass through the image vertex's position.
    out.position = float4(in.position, 0.0, 1.0);
    
    // Pass through the texture coordinate.
    // Viewport space: 0,0 top left; 1,1 bottom right.
    out.texCoord = in.texCoord;
    
    out.cameraCoord = viewportSpaceToCameraSpace(in.texCoord, true, sharedUniforms.viewportSize, sharedUniforms.cameraSize);
    out.deviceCoord = viewportSpaceToDeviceSpace(in.texCoord);
    out.uiCoord = viewportSpaceToUIPixels(in.texCoord, sharedUniforms.viewportSize, sharedUniforms.viewportOffset);
    
    return out;
}

bool isInCircle(float2 pos, float2 center, float radius)
{
    float2 distance = (center - pos) / radius;
    return length(distance) < 1;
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
    
    constexpr sampler discreteSampler(mip_filter::none,
                                      mag_filter::nearest,
                                      min_filter::nearest);
    
    const float4x4 ycbcrToRGBTransform = float4x4(
        float4(+1.0000f, +1.0000f, +1.0000f, +0.0000f),
        float4(+0.0000f, -0.3441f, +1.7720f, +0.0000f),
        float4(+1.4020f, -0.7141f, +0.0000f, +0.0000f),
        float4(-0.7010f, +0.5291f, -0.8860f, +1.0000f)
    );
    
    // Sample Y and CbCr textures to get the YCbCr color at the given texture coordinate
    float4 ycbcr = float4(capturedImageTextureY.sample(colorSampler, in.cameraCoord).r,
                          capturedImageTextureCbCr.sample(colorSampler, in.cameraCoord).rg, 1.0);
    
    
    float vignetteScale = 2000;
    float clearTreshold = 0.99;
    float4 vignetteColor = sharedUniforms.isRecording == 1 ? float4(0.1, 0.1, 0.1, 1.0) : float4(0.5, 0.5, 0.5, 1.0);
    float dist = clamp(length(((in.cameraCoord * 2 - 1) + sharedUniforms.anchorPosition.yx) / sharedUniforms.viewportSize) * vignetteScale * sharedUniforms.anchorPosition.z, 0.0f, 1.0f);
    
    float vignette = 0;
    if (sharedUniforms.anchorPosition.z > 0)
    {
        vignette = clamp((dist - clearTreshold) / (1 - clearTreshold), 0.0f, 0.9f);
    }
    
    float4 result = ycbcrToRGBTransform * ycbcr;
    
    if (sharedUniforms.hasRect == 1 && !is_null_texture(capturedSaliency))
    {
        float2 saliencyCoord = in.cameraCoord * sharedUniforms.saliencySize;
        float2 saliencyFrac = fract(saliencyCoord) - 0.5;
        
        float2 saliencyPixelUISize = viewportSpaceToUIPixels(float2(1.0, 1.0) / sharedUniforms.saliencySize, sharedUniforms.viewportSize, float2(0, 0));
        saliencyFrac /= saliencyPixelUISize;
        saliencyFrac *= max(saliencyPixelUISize.x, saliencyPixelUISize.y);
        
        if (in.cameraCoord.x >= sharedUniforms.rectMins.x && in.cameraCoord.x <= sharedUniforms.rectMaxs.x)
        {
            if (in.cameraCoord.y >= sharedUniforms.rectMins.y && in.cameraCoord.y <= sharedUniforms.rectMaxs.y)
            {
                float saliencyValue = capturedSaliency.sample(discreteSampler, in.cameraCoord).r;
                float saliencyPixelDist = length(saliencyFrac);
                if (saliencyPixelDist < 0.3 * (saliencyValue * saliencyValue))
                {
                    if (saliencyValue > 0.05)
                    {
                        result = result * 0.5 + 0.5 * float4(0.0, saliencyValue, 0.0, 0.0);
                    }
                }
            }
        }
        /*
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
        }*/
    }
    
    result = result * (1 - vignette) + vignette * vignetteColor;
    
    if (false && sharedUniforms.debugPoint.x > -0.5)
    {
        if (length(in.cameraCoord - sharedUniforms.debugPoint) < 0.05)
        {
            result = float4(1.0, 0, 0, 1);
        }
    }
    
    if (sharedUniforms.recordButtonRadius > 0)
    {
        float2 relativePos = (in.uiCoord - sharedUniforms.recordButtonCenter) / sharedUniforms.recordButtonRadius;
        float2 absPos = abs(relativePos);
        
        if (absPos.x <= 1 && absPos.y <= 1)
        {
            // Width of the outer ring as fraction of radius 0-1
            float ringWidth = 0.14;
            
            // Space between ring and fully square recording button
            // 71px/1000 when recording
            // 11px/1000 when idle
            float recordSquareMargin = 0.142 * (sharedUniforms.recordingTweenProgress) + 0.022 * (1 - sharedUniforms.recordingTweenProgress);
            
            // Rounding of inner box as fraction 0-1
            // 1 when recording
            // 97/460 when idle
            float recordSquareRounding = 1 * (1 - sharedUniforms.recordingTweenProgress) + 0.42 * sharedUniforms.recordingTweenProgress;
            
            float shouldDrawRingActive = 0;
            float shouldDrawRingIdle = 0;
            float shouldDrawRecordButton = 0;
            
            float outerDistance = 1 - length(absPos);
            
            if (outerDistance >= 0 && outerDistance < ringWidth)
            {
                if (sharedUniforms.isRecording == 1)
                {
                    // We're drawing inside the outer ring
                    float progress = (atan2(-relativePos.x, relativePos.y) / M_PI_F + 1) / 2;
                    
                    if (progress <= sharedUniforms.recordingPercentage)
                    {
                        shouldDrawRingActive = 1;
                    } else {
                        shouldDrawRingIdle = 1;
                    }
                    
                    float2 topCirclePos = float2(0, -1 + ringWidth / 2);
                    if (isInCircle(relativePos, topCirclePos, ringWidth / 2))
                    {
                        shouldDrawRingIdle = 0;
                        shouldDrawRingActive = 1;
                    }
                    
                    float dialCircleRotationRadius = 1 - ringWidth / 2;
                    float progressRadians = sharedUniforms.recordingPercentage * M_PI_F * 2 - M_PI_F / 2;
                    float2 dialCirclePos = float2(cos(progressRadians), sin(progressRadians)) * dialCircleRotationRadius;
                    
                    if (isInCircle(relativePos, dialCirclePos, ringWidth / 2))
                    {
                        shouldDrawRingIdle = 0;
                        shouldDrawRingActive = 1;
                    }
                } else {
                    shouldDrawRingIdle = 1;
                }
            } else {
                
                float boxStart = 0.5 * sqrt(2.0) * (1 - ringWidth) - recordSquareMargin;
                float2 boxCoord = 1.0 - absPos / boxStart;
                if (boxCoord.x >= 0 && boxCoord.y >= 0)
                {
                    // We're drawing inside the inner box
                    if (boxCoord.x < recordSquareRounding && boxCoord.y < recordSquareRounding)
                    {
                        float cornerDistance = length(1 - boxCoord / recordSquareRounding);
                        if (cornerDistance < 1)
                        {
                            shouldDrawRecordButton = 1;
                        } else {
                            // outside of record button, discard
                        }
                    } else {
                        shouldDrawRecordButton = 1;
                    }
                }
            }
            
            float colorMask = 1 - shouldDrawRingIdle - shouldDrawRingActive - shouldDrawRecordButton;
            result = colorMask * result;
            if (sharedUniforms.canRecord == 1 || sharedUniforms.isRecording == 1)
            {
                result += shouldDrawRecordButton * float4(0.75, 0, 0, 1.0);
            } else {
                result += shouldDrawRecordButton * float4(0.7, 0.7, 0.7, 1.0);
            }
            result += shouldDrawRingActive * float4(0.75, 0, 0, 1.0);
            result += shouldDrawRingIdle * float4(0.7, 0.7, 0.7, 1.0);
            
        }
        
        
    }
    
    //result.r = capturedSaliency.sample(colorSampler, in.cameraCoord).x;
    
    return result;
}
