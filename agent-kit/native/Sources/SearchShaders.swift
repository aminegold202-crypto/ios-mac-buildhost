import Foundation
import Metal
import simd

// G02 - Metal uniform layouts and shader source for the independent search renderer.
// Layouts must match the MSL structs compiled from `SearchShaders.source`.

struct SearchFrameU {
    var viewProj: simd_float4x4 = matrix_identity_float4x4
    var cameraPos: SIMD4<Float> = SIMD4<Float>(0, 1.7, 0.4, 0.03)   // xyz eye (glTF m), w exposure
    var fog: SIMD4<Float> = SIMD4<Float>(0.04, 0.036, 0.05, 0.0)     // rgb pre-exposure, w density
    var ambient: SIMD4<Float> = SIMD4<Float>(0.30, 0.29, 0.36, 0.35) // rgb pre-exposure, w env strength
    var misc: SIMD4<Float> = SIMD4<Float>(0, 0, 0, 0)                // x time, y light count, z special fx, w unused
}

struct SearchObjectU {
    var model: simd_float4x4 = matrix_identity_float4x4
    var normalMat: simd_float4x4 = matrix_identity_float4x4
    var tint: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1)
    var params0: SIMD4<Float> = SIMD4<Float>(-1, -1, 1, 0)   // x roughOverride, y metalOverride, z spec, w emissiveStrength
    var params1: SIMD4<Float> = SIMD4<Float>(1, 1, 0, 0)     // x normalScale, y aoStrength, z roughBias, w flags
    var emissiveColor: SIMD4<Float> = .zero
    var uv: SIMD4<Float> = SIMD4<Float>(1, 1, 0, 0)          // xy scale, zw offset
}

struct SearchLightU {
    var pos: SIMD4<Float> = .zero     // xyz (glTF m), w type: 0 dir, 1 point, 2 spot
    var dir: SIMD4<Float> = .zero     // xyz direction of travel, w range (m)
    var color: SIMD4<Float> = .zero   // rgb, w intensity
    var spot: SIMD4<Float> = .zero    // x cosOuter, y cosInner, z inverse-squared flag, w unused
}

struct SearchSpriteU {
    var model: simd_float4x4 = matrix_identity_float4x4
    var tint: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1)
    var flags: SIMD4<Float> = SIMD4<Float>(0, 0, 0, 0) // x additive, y sRGB decode
}

struct SearchPostU {
    var p0: SIMD4<Float> = SIMD4<Float>(1.05, 1.02, 0.28, 0.03) // x saturation, y contrast, z vignette, w grain
    var p1: SIMD4<Float> = SIMD4<Float>(0, 0, 0, 0)             // x time, y dof radial strength, z unused, w unused
}

/// Object flag bits (SearchObjectU.params1.w).
enum SearchMatFlags {
    static let srgbBase: UInt32 = 1
    static let additive: UInt32 = 2
    static let unlit: UInt32 = 4
    static let noCull: UInt32 = 16
    /// G02 outline overlay: additive fresnel rim using the object's smooth normal.
    static let outlineRim: UInt32 = 64
}

enum SearchShaders {
    static let scene = """
#include <metal_stdlib>
using namespace metal;

struct FrameU {
    float4x4 viewProj;
    float4 cameraPos;   // xyz eye, w exposure
    float4 fog;         // rgb, w density
    float4 ambient;     // rgb, w env strength
    float4 misc;        // x time, y light count, z special fx, w unused
};

struct LightU {
    float4 pos;         // xyz, w type (0 dir, 1 point, 2 spot)
    float4 dir;         // xyz direction of travel, w range (m)
    float4 color;       // rgb, w intensity
    float4 spot;        // x cosOuter, y cosInner, z invSq (1/0), w unused
};

struct ObjectU {
    float4x4 model;
    float4x4 normalMat;
    float4 tint;
    float4 params0;     // x roughOverride (<0 none), y metalOverride (<0 none), z spec, w emissiveStrength
    float4 params1;     // x normalScale, y aoStrength, z roughnessBias, w flags
    float4 emissiveColor;
    float4 uv;          // xy scale, zw offset
};

struct VIn {
    float3 pos [[attribute(0)]];
    float3 nrm [[attribute(1)]];
    float2 uv  [[attribute(2)]];
};

struct VOut {
    float4 clip [[position]];
    float3 wpos;
    float3 wnrm;
    float2 uv;
};

constexpr sampler smp(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(8));
constexpr sampler smpClamp(address::clamp_to_edge, filter::linear, mip_filter::linear);

static float3 srgbToLinear(float3 c) {
    float3 lo = c / 12.92;
    float3 hi = pow((c + 0.055) / 1.055, 2.4);
    return select(hi, lo, c <= 0.04045);
}

static float3 linearToSrgb(float3 c) {
    float3 lo = c * 12.92;
    float3 hi = 1.055 * pow(c, float3(1.0 / 2.4)) - 0.055;
    return select(hi, lo, c <= 0.0031308);
}

static float3 acesFilm(float3 x) {
    const float a = 2.51, b = 0.03, c = 2.43, d = 0.59, e = 0.14;
    return saturate((x * (a * x + b)) / (x * (c * x + d) + e));
}

static float distributionGGX(float NdotH, float rough) {
    float a = rough * rough;
    float a2 = a * a;
    float d = (NdotH * NdotH) * (a2 - 1.0) + 1.0;
    return a2 / max(3.14159265359 * d * d, 1e-7);
}

vertex VOut search_vertex(VIn in [[stage_in]], constant FrameU& F [[buffer(1)]], constant ObjectU& O [[buffer(2)]]) {
    float4 wp = O.model * float4(in.pos, 1.0);
    VOut o;
    o.clip = F.viewProj * wp;
    o.wpos = wp.xyz;
    o.wnrm = (O.normalMat * float4(in.nrm, 0.0)).xyz;
    o.uv = in.uv * O.uv.xy + O.uv.zw;
    return o;
}

fragment float4 search_fragment(VOut in [[stage_in]],
                                constant FrameU& F [[buffer(0)]],
                                constant ObjectU& O [[buffer(1)]],
                                constant LightU* lights [[buffer(2)]],
                                texture2d<float> baseTex [[texture(0)]],
                                texture2d<float> normalTex [[texture(1)]],
                                texture2d<float> mapsTex [[texture(2)]],
                                texture2d<float> emisTex [[texture(3)]]) {
    const uint flags = uint(O.params1.w + 0.5);
    float4 baseS = baseTex.sample(smp, in.uv);
    float3 albedo = baseS.rgb;
    if ((flags & 1u) != 0u) { albedo = srgbToLinear(saturate(albedo)); }
    albedo *= O.tint.rgb;
    float alpha = baseS.a * O.tint.w;
    float exposure = F.cameraPos.w;
    float3 V = normalize(F.cameraPos.xyz - in.wpos);

    // G02 outline overlay: additive fresnel rim in the outline colour (approximates the
    // original custom-depth overlay material MI_SoulHint/Focus/Gray, which is not shipped).
    if ((flags & 64u) != 0u) {
        float3 N0 = normalize(in.wnrm);
        float rim = pow(1.0 - saturate(abs(dot(N0, V))), 2.2);
        return float4(O.tint.rgb * (rim + 0.04) * O.tint.w * exposure, 1.0);
    }

    // Unlit path (light planes, glow panels, effect cards): straight alpha, blend state decides.
    if ((flags & 4u) != 0u) {
        float3 c = albedo * exposure;
        if ((flags & 2u) != 0u) { return float4(c * alpha, alpha); }
        return float4(c, alpha);
    }

    float3 N = normalize(in.wnrm);
    if (!(flags & 16u)) { N = faceforward(N, -V, N); }

    // Normal mapping in a derivative cotangent frame.
    float3 nTS = normalTex.sample(smp, in.uv).xyz * 2.0 - 1.0;
    nTS.xy *= O.params1.x;
    float2 duvdx = dfdx(in.uv);
    float2 duvdy = dfdy(in.uv);
    float3 dPdx = dfdx(in.wpos);
    float3 dPdy = dfdy(in.wpos);
    float3 dp2perp = cross(dPdy, N);
    float3 dp1perp = cross(N, dPdx);
    float3 T = dp2perp * duvdx.x + dp1perp * duvdy.x;
    float3 B = dp2perp * duvdx.y + dp1perp * duvdy.y;
    float invmax = rsqrt(max(dot(T, T), dot(B, B)) + 1e-12);
    float3 Nm = normalize(T * (invmax * nTS.x) + B * (invmax * nTS.y) + N * nTS.z);
    if (!(flags & 16u)) { Nm = faceforward(Nm, -V, Nm); }

    float4 maps = mapsTex.sample(smp, in.uv);
    float ao = mix(1.0, maps.r, O.params1.y);
    float rough = (O.params0.x >= 0.0) ? O.params0.x : clamp(maps.g + O.params1.z, 0.04, 1.0);
    float metal = (O.params0.y >= 0.0) ? O.params0.y : saturate(maps.b);
    rough = clamp(rough, 0.045, 1.0);
    metal = saturate(metal);

    float3 diffuseColor = albedo * (1.0 - metal);
    float3 F0 = mix(float3(0.04 * O.params0.z), albedo, metal);
    float NdotV = max(dot(Nm, V), 1e-4);

    float3 col = float3(0.0);
    int n = int(F.misc.y + 0.5);
    for (int i = 0; i < n; ++i) {
        LightU L = lights[i];
        float3 Ldir;
        float3 radiance;
        if (L.pos.w < 0.5) {
            Ldir = normalize(-L.dir.xyz);
            radiance = L.color.rgb * L.color.w;
        } else {
            float3 dv = L.pos.xyz - in.wpos;
            float dist2 = dot(dv, dv);
            float dist = sqrt(dist2);
            Ldir = dv / max(dist, 1e-4);
            float range = max(L.dir.w, 0.01);
            float ratio = dist / range;
            float win = saturate(1.0 - ratio * ratio * ratio * ratio);
            win *= win;
            float atten;
            if (L.spot.z > 0.5) {
                atten = win / (dist2 + 0.25);        // inverse-square, glTF metres
            } else {
                atten = win / (1.0 + dist2 * 0.35);  // legacy unitless falloff (approximation)
            }
            if (L.pos.w > 1.5) {
                float cd = dot(-Ldir, normalize(L.dir.xyz));
                float t = clamp((cd - L.spot.x) / max(L.spot.y - L.spot.x, 1e-4), 0.0, 1.0);
                atten *= t * t * (3.0 - 2.0 * t);
            }
            radiance = L.color.rgb * (L.color.w * atten);
        }
        float NdotL = max(dot(Nm, Ldir), 0.0);
        if (NdotL <= 0.0) { continue; }
        float3 H = normalize(Ldir + V);
        float NdotH = max(dot(Nm, H), 0.0);
        float VdotH = max(dot(V, H), 0.0);
        float D = distributionGGX(NdotH, rough);
        float k = (rough + 1.0) * (rough + 1.0) / 8.0;
        float G = (NdotL / (NdotL * (1.0 - k) + k)) * (NdotV / (NdotV * (1.0 - k) + k));
        float3 Fh = F0 + (float3(1.0) - F0) * pow(1.0 - VdotH, 5.0);
        float3 spec = (D * G / max(4.0 * NdotL * NdotV, 1e-4)) * Fh;
        col += (diffuseColor * 0.31830988618 + spec) * radiance * NdotL;
    }

    // Ambient / sky fill.
    float hemi = 0.65 + 0.35 * Nm.y;
    col += diffuseColor * F.ambient.rgb * hemi * ao;
    float3 Rv = reflect(-V, Nm);
    float fres = pow(1.0 - NdotV, 5.0);
    float3 Fenv = F0 + (max(float3(1.0 - rough), F0) - F0) * fres;
    float3 envUp = mix(F.ambient.rgb * 0.35, F.ambient.rgb * 1.6, saturate(Rv.y * 0.5 + 0.5));
    col += envUp * Fenv * F.ambient.w * ao * (1.0 - rough * 0.6);

    if (O.params0.w > 0.0) {
        float3 e = emisTex.sample(smp, in.uv).rgb;
        col += O.emissiveColor.rgb * e * O.params0.w;
    }

    col *= exposure;

    // Simple distance fog (pre-tonemap); F.fog.w is tunable and defaults to off.
    float camDist = length(F.cameraPos.xyz - in.wpos);
    float fogF = saturate(1.0 - exp(-F.fog.w * camDist));
    col = mix(col, F.fog.rgb * exposure, fogF * 0.6);

    return float4(col, 1.0);
}
"""

    static let sprite = """
struct SpriteU {
    float4x4 model;
    float4 tint;
    float4 flags;       // x additive, y sRGB decode, z/w unused
};

struct SOut {
    float4 clip [[position]];
    float2 uv;
};

// NOTE: vertex buffer index 0 is occupied by VIn via the vertex descriptor; explicit vertex
// buffers start at index 1 (same convention as bar_vertex). Fragment buffers are separate.
vertex SOut search_sprite_vertex(VIn in [[stage_in]],
                                 constant FrameU& F [[buffer(1)]],
                                 constant SpriteU& S [[buffer(2)]]) {
    float4 wp = S.model * float4(in.pos, 1.0);
    SOut o;
    o.clip = F.viewProj * wp;
    o.uv = in.uv;
    return o;
}

fragment float4 search_sprite_fragment(SOut in [[stage_in]],
                                       constant FrameU& F [[buffer(0)]],
                                       constant SpriteU& S [[buffer(1)]],
                                       texture2d<float> tex [[texture(0)]]) {
    float4 t = tex.sample(smpClamp, in.uv);
    float3 c = t.rgb;
    if (S.flags.y > 0.5) { c = srgbToLinear(saturate(c)); }
    c *= S.tint.rgb * F.cameraPos.w;
    float a = t.a * S.tint.w;
    if (S.flags.x > 0.5) { return float4(c * a, a); }
    return float4(c, a);
}
"""

    static let post = """
struct PostU {
    float4 p0;          // x saturation, y contrast, z vignette, w grain
    float4 p1;          // x time, y dof radial strength, z/w unused
};

struct POut {
    float4 clip [[position]];
    float2 uv;
};

vertex POut search_post_vertex(uint vid [[vertex_id]]) {
    float2 p = float2((vid == 1) ? 3.0 : -1.0, (vid == 2) ? 3.0 : -1.0);
    POut o;
    o.clip = float4(p, 0.0, 1.0);
    o.uv = float2(p.x * 0.5 + 0.5, 1.0 - (p.y * 0.5 + 0.5));
    return o;
}

fragment float4 search_post_fragment(POut in [[stage_in]],
                                     constant PostU& P [[buffer(0)]],
                                     texture2d<float> sceneTex [[texture(0)]]) {
    float2 uv = in.uv;
    float3 c = sceneTex.sample(smpClamp, uv).rgb;
    float dof = P.p1.y;
    if (dof > 0.0001) {
        // Cheap radial DOF approximation: blur grows towards the frame edges.
        float2 d = uv - 0.5;
        float3 acc = c;
        float wsum = 1.0;
        for (int i = 1; i <= 6; ++i) {
            float f = float(i) / 6.0;
            float2 off = d * f * 0.045 * dof;
            float w = 1.0 - f * 0.6;
            acc += sceneTex.sample(smpClamp, uv + off).rgb * w;
            acc += sceneTex.sample(smpClamp, uv - off).rgb * w;
            wsum += 2.0 * w;
        }
        c = acc / wsum;
    }
    c = acesFilm(c);
    float lum = dot(c, float3(0.2126, 0.7152, 0.0722));
    c = mix(float3(lum), c, P.p0.x);
    c = saturate((c - 0.5) * P.p0.y + 0.5);
    float2 q = uv - 0.5;
    float vig = 1.0 - P.p0.z * smoothstep(0.35, 0.95, length(q) * 1.25);
    c *= vig;
    float2 gp = uv * float2(1920.0, 1080.0) + float2(P.p1.x * 61.0, P.p1.x * 37.0);
    float n = fract(sin(dot(floor(gp), float2(12.9898, 78.233))) * 43758.5453) - 0.5;
    c += n * P.p0.w;
    c = saturate(c);
    c = linearToSrgb(c);
    return float4(c, 1.0);
}
"""

    static let source: String = scene + "\n" + sprite + "\n" + post
}
