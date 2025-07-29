//
//  ShaderTypes.h
//  TrashScan
//
//  Created by Max Maton on 23/05/2025.
//

//
//  Header containing types and enum constants shared between Metal shaders and C/ObjC source
//
#ifndef ShaderTypes_h
#define ShaderTypes_h

#include <simd/simd.h>


// Buffer index values shared between shader and C code to ensure Metal shader buffer inputs match
//   Metal API buffer set calls
typedef enum BufferIndices {
    kBufferIndexMeshPositions    = 0,
    kBufferIndexMeshGenerics     = 1,
    kBufferIndexInstanceUniforms = 2,
    kBufferIndexSharedUniforms   = 3
} BufferIndices;

// Attribute index values shared between shader and C code to ensure Metal shader vertex
//   attribute indices match the Metal API vertex descriptor attribute indices
typedef enum VertexAttributes {
    kVertexAttributePosition  = 0,
    kVertexAttributeTexcoord  = 1,
    kVertexAttributeNormal    = 2
} VertexAttributes;

// Texture index values shared between shader and C code to ensure Metal shader texture indices
//   match indices of Metal API texture set calls
typedef enum TextureIndices {
    kTextureIndexColor    = 0,
    kTextureIndexY        = 1,
    kTextureIndexCbCr     = 2,
    kTextureIndexSaliency = 3,
} TextureIndices;

// Structure shared between shader and C code to ensure the layout of shared uniform data accessed in
//    Metal shaders matches the layout of uniform data set in C code
typedef struct {
    // Camera Uniforms
    //matrix_float4x4 projectionMatrix;
    //matrix_float4x4 viewMatrix;
    
    vector_float2 viewportSize;
    vector_float2 viewportOffset;
    vector_float2 cameraSize;
    vector_float3 anchorPosition;
    vector_float2 saliencySize;
    int hasAnchor;
    int isRecording;
    float recordingTweenProgress;
    int hasRect;
    int canRecord;
    vector_float2 rectMins;
    vector_float2 rectMaxs;
    float recordingPercentage;
    
    vector_float2 recordButtonCenter;
    float recordButtonRadius;
    
    vector_float2 debugPoint;
} SharedUniforms;

#endif /* ShaderTypes_h */
