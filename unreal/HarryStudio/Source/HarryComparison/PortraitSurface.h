#pragma once
#include <array>
#include <cmath>
#include <utility>
#include <vector>

// Centimetres in Unreal coordinates. The surface is evaluated directly on the
// two interpolated pose samples, so it has no independent playback clock.
namespace HarryStudio
{
struct V
{
    float x = 0, y = 0, z = 0;
    V operator+(V b) const { return {x+b.x,y+b.y,z+b.z}; }
    V operator-(V b) const { return {x-b.x,y-b.y,z-b.z}; }
    V operator*(float s) const { return {x*s,y*s,z*s}; }
    V& operator+=(V b) { return *this = *this+b; }
    float Dot(V b) const { return x*b.x+y*b.y+z*b.z; }
    V Cross(V b) const { return {y*b.z-z*b.y,z*b.x-x*b.z,x*b.y-y*b.x}; }
    float Length() const { return std::sqrt(Dot(*this)); }
    V Unit() const { float d=Length(); return d>1.e-7f ? *this*(1.f/d) : V{}; }
};

enum Region { Robe, Knit, Face, Hair, Fingers, Metal, Lens, Count };
struct Corner
{
    int point;
    float u, v, ao, rough, spec;
};
struct Section
{
    std::vector<Corner> corners;
    std::vector<int> indices;
    std::vector<V> tangent, bitangent;
};
struct Rule
{
    int a, b;
    float height = 0, roundness = 0;
    int region = -1;
};
struct Surface
{
    std::array<Section,Count> sections;
    std::vector<Rule> rules;
    std::vector<V> positions, normals, directions;
    std::vector<int> baseIndices;
    std::vector<std::array<int,6>> patches;
    std::vector<float> limit;
    std::vector<std::pair<int,int>> blendEdges;
    std::vector<V> smooth, corrected;
    std::vector<float> weight;
    int lensStart = 0;
    int triangles = 0;
    bool Build(const std::array<std::vector<Corner>,4>& source);
    void Evaluate(const std::vector<V>& pose);
};
}
