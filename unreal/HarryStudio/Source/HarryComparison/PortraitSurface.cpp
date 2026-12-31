#include "PortraitSurface.h"
#include <algorithm>
#include <map>
#include <tuple>

namespace HarryStudio
{
namespace
{
constexpr int BasePoints = 18449;
constexpr int Rings = 6;
constexpr int Sides = 48;
float Clamp01(float a) { return std::clamp(a,0.f,1.f); }
float Gauss(float x,float y) { return std::exp(-x*x-y*y); }

// The face map has two separate mouth islands. Work on the exterior one only.
// UV coordinates here already include the HD lip correction.
float Relief(const Corner& c, int section)
{
    float u=c.u*256.f, v=c.v*128.f;
    if (section==Face && u>56.f && u<200.f)
    {
        float x=std::abs(u-127.5f);
        float dx=x-24.25f, dy=v-49.f;
        float edge=std::sqrt(dx*dx/111.f+dy*dy/22.f);
        float eyes=.34f*Gauss(dx/8.6f,dy/4.1f)+.135f*Gauss((edge-1.f)/.38f,0)
                  -.095f*Gauss(dx/11.f,(dy+6.f)/2.f);
        float brow=.21f*Gauss((x-24.f)/16.f,(v-35.f)/4.8f);
        float cheeks=.29f*Gauss((x-29.f)/16.f,(v-65.f)/12.f);
        float nose=.19f*Gauss(x/4.4f,(v-60.f)/13.f)+.14f*Gauss((x-8.f)/3.5f,(v-73.f)/3.7f)
                  -.12f*Gauss((x-6.5f)/2.4f,(v-75.f)/1.5f);
        float seam=88.4f-.35f*std::cos(.38f*x);
        float lip=(.18f*Gauss((x-4.f)/8.f,(v-85.8f)/2.4f)+.215f*Gauss(x/12.f,(v-91.f)/2.7f)
                  -.11f*Gauss(x/17.f,(v-seam)/1.4f));
        float chin=.16f*Gauss(x/16.f,(v-103.f)/7.f)-.085f*Gauss(x/11.f,(v-97.f)/3.f);
        return eyes+brow+cheeks+nose+lip+chin;
    }
    if (section==Knit)
    {
        // Follow the ribbed pullover and raise the embroidered badge.
        if (u<32.f || (u>222.f && v<60.f))
            return .066f*std::cos(u*1.37f+.78f*std::sin(v*.78f));
        float x=std::abs(u-33.7f);
        if (v>20.f && v<34.f && x<10.f)
            return .23f*Clamp01((9.1f-x)*1.6f)*Clamp01(v-20.f)*Clamp01(33.f-v-.42f*x);
        return .095f*std::sin(.62f*v+.00135f*(u-126.f)*(u-126.f));
    }
    if (section==Robe) return .064f*std::sin(v*.67f+std::cos(u*.135f));
    return 0.f;
}
int Zone(int slot,const Corner& c)
{
    if (slot==2) return Face;
    if (slot==3) return Metal;
    if (slot==1) return Knit;
    // Distinguish the original packed surface categories on Harry0.
    if (std::abs(c.rough-.745f)<.01f) return Hair;
    if (std::abs(c.rough-.65f)<.01f) return Fingers;
    return Robe;
}
int Rim(int side,int i)
{
    // The bridge and temples replace two vertices on each 48 x 8 rim.
    return (side ? 8811 : 8308) + 8*i + 3 - (i>=23 ? 1 : 0);
}
}

bool Surface::Build(const std::array<std::vector<Corner>,4>& source)
{
    using Edge = std::pair<int,int>;
    using Wedge = std::tuple<int,float,float>;
    std::map<Edge,int> mids;
    std::array<std::map<Wedge,int>,Count> lookup;
    directions.resize(BasePoints);
    for (int i=0;i<BasePoints;++i) rules.push_back({i,i});
    auto midpoint = [&](Corner a, Corner b)
    {
        Edge e=std::minmax(a.point,b.point);
        auto result=mids.emplace(e,int(rules.size()));
        if (result.second) rules.push_back({e.first,e.second});
        return Corner{result.first->second,(a.u+b.u)*.5f,(a.v+b.v)*.5f,
                      (a.ao+b.ao)*.5f,a.rough,a.spec};
    };
    for (int slot=0;slot<4;++slot)
    {
        const auto& input=source[slot];
        if (input.empty() || input.size()%3) return false;
        for (size_t i=0;i<input.size();i+=3)
        {
            const Corner a=input[i], b=input[i+1], c=input[i+2];
            for (int index : {a.point,b.point,c.point}) if (index<0 || index>=BasePoints) return false;
            baseIndices.insert(baseIndices.end(),{a.point,b.point,c.point});
            int zone=Zone(slot,a);
            Section& dst=sections[zone];
            auto insert = [&](Corner corner)
            {
                auto id=lookup[zone].emplace(Wedge{corner.point,corner.u,corner.v},int(dst.corners.size()));
                if (id.second)
                {
                    dst.corners.push_back(corner);
                    Rule& r=rules[corner.point];
                    if (r.region<0)
                    {
                        r.region=zone;
                        r.roundness=zone==Hair ? .78f : zone==Face ? .94f : zone==Metal ? .66f : .53f;
                        r.height=Relief(corner,zone);
                    }
                }
                return id.first->second;
            };
            int p=insert(a),q=insert(b),r=insert(c);
            int s=insert(midpoint(a,b)),t=insert(midpoint(b,c)),u=insert(midpoint(c,a));
            patches.push_back({a.point,b.point,c.point,dst.corners[s].point,
                               dst.corners[t].point,dst.corners[u].point});
            dst.indices.insert(dst.indices.end(),{p,s,u,s,q,t,u,t,r,s,t,u});
        }
    }
    lensStart=int(rules.size());
    // Smooth the coarse control cage before refining. Keep seams and tips
    // anchored. Shared edges are visited once irrespective of UV splits.
    limit.resize(lensStart);
    smooth.resize(BasePoints);
    weight.resize(BasePoints);
    for (auto& pair : mids)
    {
        const auto& e=pair.first;
        int zone=rules[e.first].region;
        if ((zone!=Face && zone!=Hair) || zone!=rules[e.second].region) continue;
        if (e.second>=11731) continue;
        blendEdges.push_back(e);
        weight[e.first]+=1; weight[e.second]+=1;
    }
    auto& glass=sections[Lens];
    for (int side=0;side<2;++side)
    {
        int start=int(glass.corners.size());
        glass.corners.push_back({lensStart+start,.5f,.5f,1.f,.12f,.5f});
        for (int ring=1;ring<=Rings;++ring)
        {
            for (int i=0;i<Sides;++i)
            {
                float angle=i*6.2831853f/Sides;
                float radial=.5f*ring/Rings;
                int current=start+1+(ring-1)*Sides+i;
                int next=current+1-(i==Sides-1 ? Sides : 0);
                glass.corners.push_back({lensStart+current,.5f+radial*std::cos(angle),
                                         .5f+radial*std::sin(angle),1.f,.12f,.5f});
                int a=side ? next : current,b=side ? current : next;
                if (ring==1) glass.indices.insert(glass.indices.end(),{start,a,b});
                else glass.indices.insert(glass.indices.end(),{a-Sides,a,b,b,b-Sides,a-Sides});
            }
        }
    }
    positions.resize(rules.size()+glass.corners.size());
    normals.resize(positions.size());
    for (auto& part : sections)
    {
        if (part.corners.empty()) return false;
        triangles+=int(part.indices.size()/3);
        part.tangent.resize(part.corners.size());
        part.bitangent.resize(part.corners.size());
    }
    return true;
}

void Surface::Evaluate(const std::vector<V>& inputPose)
{
    // Half-float height quantization can flatten a sub-millimetre robe seam
    // into a straight line. Restore clearance on the short edge only.
    corrected=inputPose;
    for (const auto& ids : patches)
    {
        V a=corrected[ids[0]],b=corrected[ids[1]],c=corrected[ids[2]];
        if (a.z!=b.z || a.z!=c.z) continue;
        V axis=(b-a).Cross(c-a);
        if (axis.Dot(axis)>1.e-17f) continue;
        int nearest=(b-a).Dot(b-a)<(c-a).Dot(c-a) ? ids[1] : ids[2];
        corrected[nearest].z+=.012f;
    }
    const auto& pose=corrected;
    std::fill(smooth.begin(),smooth.end(),V{});
    for (auto e : blendEdges)
    {
        smooth[e.first]+=pose[e.second]-pose[e.first];
        smooth[e.second]+=pose[e.first]-pose[e.second];
    }
    for (int i=0;i<BasePoints;++i)
    {
        if (weight[i]<4.f) { smooth[i]={}; continue; }
        V d=smooth[i]*((rules[i].region==Face ? .51f : .37f)/weight[i]);
        smooth[i]=d*std::min(1.f,.245f/(d.Length()+.0001f));
    }
    // The supplied baked normals reverse for part of the fall. Rebuild from
    // the oriented faces after interpolation to avoid inverting the relief.
    std::fill(directions.begin(),directions.end(),V{});
    for (size_t i=0;i<baseIndices.size();i+=3)
    {
        int a=baseIndices[i],b=baseIndices[i+1],c=baseIndices[i+2];
        V n=(pose[b]-pose[a]).Cross(pose[c]-pose[a]);
        directions[a]+=n; directions[b]+=n; directions[c]+=n;
    }
    for (auto& n : directions) n=n.Unit();
    for (int i=0;i<lensStart;++i)
    {
        const Rule& rule=rules[i];
        V a=pose[rule.a]+smooth[rule.a],b=pose[rule.b]+smooth[rule.b],na=directions[rule.a],nb=directions[rule.b];
        V direction=(na+nb).Unit();
        V offset{};
        if (rule.a!=rule.b)
        {
            // Project the midpoint onto both endpoint tangent planes. Limit
            // curvature near garment edges, especially at the animated cuffs.
            float amount=rule.roundness*.125f*Clamp01((na.Dot(nb)+.12f)*1.7f);
            offset=(na*((b-a).Dot(na))+nb*((a-b).Dot(nb)))*(-amount);
        }
        positions[i]=(a+b)*.5f+offset+direction*rule.height;
    }
    // Give the 35 existing attached locks a swept part, longitudinal grooves
    // and a split ridge. Preserve the collar of triangles at every root.
    for (int lock=0;lock<35;++lock)
    {
        int root=11731+lock*100;
        for (int j=0;j<11;++j)
        {
            int begin=root+j*9;
            V across=(pose[begin]-pose[begin+4]).Unit();
            V lift=(pose[begin+2]-pose[begin+7]).Unit();
            float f=j*.1f;
            float arch=std::sin(f*3.14159265f);
            float sweep=(lock%2 ? -.32f : .34f)*f*f;
            for (int k=0;k<9;++k)
            {
                const float groove=(k==2 || k==6 ? -.095f : .059f)*arch;
                positions[begin+k]+=lift*(arch*(.36f+.064f*(lock%4)))+
                    across*sweep+directions[begin+k]*groove;
            }
        }
        positions[root+99]+=(pose[root+90]-pose[root+94]).Unit()*(lock%2 ? -.32f : .34f);
    }
    for (int i=BasePoints;i<lensStart;++i)
    {
        const auto& r=rules[i];
        if (r.region==Hair && r.a>=11731 && r.b<15231)
        {
            positions[i]+=((positions[r.a]-pose[r.a])+(positions[r.b]-pose[r.b]))*.5f;
            // A pair of raised continuous ridges runs into each existing tip.
            int local=(r.a-11731)%100, col=local%9;
            if (local<90 && (col==1 || col==3) && (r.b-r.a==1 || r.b-r.a==10))
            {
                float t=local/90.f;
                positions[i]+=(directions[r.a]+directions[r.b]).Unit()*(.09f*std::sin(3.14159265f*t));
            }
        }
        else if (r.region==Hair && r.b>=11731)
            positions[i]+=(positions[r.b]-pose[r.b])*.5f;
    }

    // Damp relief on narrow moving pleats before a child triangle turns
    // inside out. A shared point takes the strictest limit on either side.
    for (int pass=0;pass<24;++pass)
    {
        bool adjusted=false;
        std::fill(limit.begin(),limit.end(),1.f);
        for (const auto& ids : patches)
        {
            V axis=(pose[ids[1]]-pose[ids[0]]).Cross(pose[ids[2]]-pose[ids[0]]);
            float area=axis.Dot(axis);
            if (area<1.e-17f) continue;
            V a=positions[ids[0]],b=positions[ids[1]],c=positions[ids[2]];
            V s=positions[ids[3]],t=positions[ids[4]],u=positions[ids[5]];
            float minimum=std::min({(s-a).Cross(u-a).Dot(axis),(b-s).Cross(t-s).Dot(axis),
                                    (t-u).Cross(c-u).Dot(axis),(t-s).Cross(u-s).Dot(axis)});
            if (minimum>=.028f*area) continue;
            adjusted=true;
            float factor=pass>=4 ? 0.f : Clamp01(.45f+.55f*minimum/(.028f*area));
            for (int id : ids) limit[id]=std::min(limit[id],factor);
            if (ids[0]>=11731 && ids[0]<15231)
            {
                int root=11731+(ids[0]-11731)/100*100;
                limit[root]=std::min(limit[root],factor);
            }
        }
        if (!adjusted) break;
        for (int i=0;i<lensStart;++i)
        {
            int parent=rules[i].a;
            if (parent>=11731 && parent<15231)
                limit[i]=std::min(limit[i],limit[11731+(parent-11731)/100*100]);
            if (limit[i]>=1.f) continue;
            V base=(pose[rules[i].a]+pose[rules[i].b])*.5f;
            positions[i]=base+(positions[i]-base)*limit[i];
        }
    }

    // Seat each transparent convex lens slightly inside the wire rim.
    for (int side=0;side<2;++side)
    {
        int first=lensStart+side*(1+Rings*Sides);
        V center{};
        for (int i=0;i<Sides;++i) center+=pose[Rim(side,i)];
        center=center*(1.f/Sides);
        V front=(pose[Rim(side,0)]-center).Cross(pose[Rim(side,12)]-center).Unit()*(side ? -1.f : 1.f);
        positions[first]=center+front*.235f;
        for (int ring=1;ring<=Rings;++ring)
        {
            float t=float(ring)/Rings;
            for (int i=0;i<Sides;++i)
                positions[first+1+(ring-1)*Sides+i]=center+(pose[Rim(side,i)]-center)*(1.022f*t)+front*(.235f*(1-t*t));
        }
    }

    std::fill(normals.begin(),normals.end(),V{});
    for (auto& part : sections)
    {
        std::fill(part.tangent.begin(),part.tangent.end(),V{});
        std::fill(part.bitangent.begin(),part.bitangent.end(),V{});
        for (size_t i=0;i<part.indices.size();i+=3)
        {
            const int a=part.indices[i],b=part.indices[i+1],c=part.indices[i+2];
            const auto &p=part.corners[a],&q=part.corners[b],&r=part.corners[c];
            V e=positions[q.point]-positions[p.point],f=positions[r.point]-positions[p.point];
            V n=e.Cross(f);
            normals[p.point]+=n; normals[q.point]+=n; normals[r.point]+=n;
            float du=q.u-p.u,dv=q.v-p.v,su=r.u-p.u,sv=r.v-p.v;
            float sign=du*sv-dv*su>=0 ? 1.f : -1.f;
            V tx=(e*sv-f*dv)*sign,ty=(f*du-e*su)*sign;
            for (int k : {a,b,c}) { part.tangent[k]+=tx; part.bitangent[k]+=ty; }
        }
    }
    for (auto& n : normals) n=n.Unit();
    for (auto& part : sections)
    {
        for (size_t k=0;k<part.corners.size();++k)
        {
            V n=normals[part.corners[k].point], t=part.tangent[k];
            t=(t-n*n.Dot(t)).Unit();
            if (t.Dot(t)<.5f) t=n.Cross(std::abs(n.z)<.9f ? V{0,0,1} : V{0,1,0}).Unit();
            part.tangent[k]=t;
        }
    }
}
}
