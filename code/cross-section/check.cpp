// CPU harness for the exact HLSL fragment block in Window.hlsl.
#include <cmath>
#include <iostream>
#include <string>

struct float2 {
    float x, y;
    float2(float a, float b) : x(a), y(b) {}
};
struct float3 { float x, y, z; };
struct Axis { float3 xyz; };
struct Fragment { float3 positionWS; };
float3 operator-(float3 a, float3 b) { return {a.x-b.x, a.y-b.y, a.z-b.z}; }
float dot(float3 a, float3 b) { return a.x*b.x + a.y*b.y + a.z*b.z; }
float length(float3 v) { return std::sqrt(dot(v, v)); }
float step(float edge, float x) { return x >= edge ? 1.f : 0.f; }

constexpr float3 centre{4,5,6};

bool discarded(Fragment input, float enabled = 1, float3 normal = {0,0,1},
               float3 right = {1,0,0}, float3 up = {0,1,0}) {
    using std::abs;
    const float _ClipEnabled = enabled;
    const Axis _ClippingPlanePos{centre}, _ClippingPlaneNorm{normal};
    const Axis _ClippingPlaneRight{right}, _ClippingPlaneUp{up};
    const float2 _ClippingPlaneHalfSize{2,1};
    bool cut = false;
    auto clip = [&](float distance) { cut = distance < 0; };
    #include "Window.hlsl"
    return cut;
}

int main() {
    int checks = 0, failures = 0;
    auto check = [&](const std::string& name, bool actual, bool expected) {
        ++checks;
        if (actual != expected) {
            std::cerr << "Failed: " << name << '\n';
            ++failures;
        }
    };
    // Centre (4,5,6), half width 2, half height 1. Negative depth is cut.
    check("inside", discarded({{4,5,5}}), true);
    check("on the plane", discarded({{4,5,6}}), false);
    check("positive depth", discarded({{4,5,7}}), false);
    check("upper right corner", discarded({{6,6,5}}), true);
    check("lower left corner", discarded({{2,4,5}}), true);
    check("outside width", discarded({{6.001f,5,5}}), false);
    check("outside height", discarded({{4,3.999f,5}}), false);
    check("disabled", discarded({{4,5,5}}, 0), false);
    check("zero normal", discarded({{4,5,5}}, 1, {0,0,0}), false);

    // Turn the window around Y. The depth test now runs along X.
    auto turned = [](float3 p) {
        return discarded({p}, 1, {1,0,0}, {0,0,-1}, {0,1,0});
    };
    check("rotated inside", turned({3,5,7}), true);
    check("rotated outside", turned({3,5,9}), false);
    check("rotated positive depth", turned({5,5,5}), false);

    // The points in media/window-mask.tex. A and C have equal depth and different heights.
    // The viewer uses -forward as its normal. Check the same local points
    // in the original frame and after a quarter turn about Y.
    struct Sample { const char* name; float u, v, d; bool cut; };
    constexpr Sample diagram[] = {
        {"A", -1,     0.5f, -1, true},
        {"B",  1,    -0.5f,  1, false},
        {"C",  0.5f,  1.5f, -1, false},
    };
    for (const auto& p : diagram) {
        const float3 front{centre.x + p.u, centre.y + p.v, centre.z - p.d};
        const float3 side {centre.x + p.d, centre.y + p.v, centre.z + p.u};
        const bool frontCut = discarded({front}, 1, {0,0,-1});
        const bool sideCut = discarded({side}, 1, {1,0,0}, {0,0,1});
        check(std::string(p.name) + " in the original frame", frontCut, p.cut);
        check(std::string(p.name) + " after rotation", sideCut, p.cut);
    }
    std::cout << checks << " checks, " << failures << " failures\n";
    return failures ? 1 : 0;
}
