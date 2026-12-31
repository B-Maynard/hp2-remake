"""Generate the seven UE portrait materials in the editor. No runtime Python."""
import unreal as ue

library = ue.MaterialEditingLibrary
properties = ue.MaterialProperty
assets = ue.EditorAssetLibrary

# Relative to the face sheet in texels. The mask follows both eye islands.
EYES = """
float2 xy = (HCoord - float2(.5,.385)) * float2(256,128);
xy.x = abs(xy.x)-24.25;
float eye = 1.0-smoothstep(.74,1.12,length(xy/float2(10.7,4.65)));
float iris = 1.0-smoothstep(4.4,5.5,length(xy));
"""
HAIR = """
float2 st = HCoord*float2(256,256);
float flow = st.x + 2.25*sin(st.y*.106+st.x*.09)+.82*sin(st.y*.255+st.x*.12);
float phase = flow*5.45;
float strand = sin(phase)*saturate(1.0-fwidth(phase)*.26);
float wave = sin(flow*1.71+.47*sin(st.y*.31))*saturate(1.0-fwidth(flow)*.46);
"""
WEAVE = """
float2 grid = HCoord * float2(310,355);
float2 freq = fwidth(grid);
float2 thread = sin(grid*6.2831853)*saturate(1.0-freq*1.95);
float stitch = thread.x*thread.y;
"""
# UV derivatives of the actual paint provide broad relief. The woven pattern
# and hair streaks fade with pixel footprint to avoid distant aliasing.
BUMP = """
float h = sqrt(max(.00001,dot(HPaint.rgb,float3(.24,.65,.11))));
float2 dx=ddx(HCoord), dy=ddy(HCoord);
float d=dx.x*dy.y-dx.y*dy.x;
float2 gradient = float2(ddx(h)*dy.y-ddy(h)*dx.y,ddy(h)*dx.x-ddx(h)*dy.x);
gradient *= sign(d)/max(abs(d),1.e-10);
gradient = clamp(gradient*.0035,-.26,.26);
"""
WINDOW = """
float3 direction=reflect(-normalize(HView),normalize(HNormal));
float3 w=normalize(float3(-.79,.51,.34));
float2 delta=float2(dot(direction-w,normalize(float3(.51,.79,0))),
                    dot(direction-w,normalize(float3(-.32,.20,-.94))));
float pane=(1-smoothstep(.065,.104,abs(delta.x+.20*delta.y)))*
           (1-smoothstep(.21,.29,abs(delta.y)))*smoothstep(.004,.014,abs(delta.x+.20*delta.y));
float edge=pow(saturate(1-abs(dot(normalize(HNormal),normalize(HView)))),3);
float reflection=saturate(.027+edge*.36+pane*.20);
"""


class Graph:
    def __init__(self, name, shading=None, translucent=False):
        self.name = name
        path = "/Game/Studio/" + name
        if assets.does_asset_exist(path):
            self.mat = assets.load_asset(path)
            library.delete_all_material_expressions(self.mat)
        else:
            self.mat = ue.AssetToolsHelpers.get_asset_tools().create_asset(
                name, "/Game/Studio", ue.Material, ue.MaterialFactoryNew())
        if not self.mat:
            raise RuntimeError("Cannot create " + path)
        self.mat.set_editor_property("two_sided", True)
        self.mat.set_editor_property("blend_mode",
            ue.BlendMode.BLEND_TRANSLUCENT if translucent else ue.BlendMode.BLEND_OPAQUE)
        if shading is not None:
            self.mat.set_editor_property("shading_model", shading)
        self.row = 0

    def node(self, kind, x, y, **fields):
        expression = library.create_material_expression(self.mat, kind, x, y)
        if not expression:
            raise RuntimeError(f"{self.name} could not create {kind}")
        for key, value in fields.items():
            expression.set_editor_property(key, value)
        return expression

    def output(self, src, pin, channel=""):
        if not library.connect_material_property(src, channel, pin):
            raise RuntimeError(f"{self.name} could not set {pin}")

    def custom(self, label, code, scalar=False, **inputs):
        typ = ue.CustomMaterialOutputType
        expr = self.node(ue.MaterialExpressionCustom, -480, 225*self.row-650,
                         code=code, description=label,
                         output_type=typ.CMOT_FLOAT1 if scalar else typ.CMOT_FLOAT3)
        self.row += 1
        pins = []
        for name in inputs:
            pin = ue.CustomInput()
            pin.set_editor_property("input_name", name)
            pins.append(pin)
        try:
            expr.set_editor_property("inputs", pins)
        except Exception:
            # Newer editors can expose pin editing through the library instead.
            if not hasattr(library, "add_custom_input"):
                raise
            for pin_name in inputs:
                library.add_custom_input(expr, pin_name)
        for name, source in inputs.items():
            src, channel = source if isinstance(source, tuple) else (source, "")
            if not library.connect_material_expressions(src, channel, expr, name):
                raise RuntimeError(f"{self.name} could not connect {name} on {label}")
        return expr

    def finish(self):
        library.recompile_material(self.mat)
        if not assets.save_loaded_asset(self.mat, only_if_is_dirty=False):
            raise RuntimeError("Could not save " + self.name)
        ue.log("Saved portrait material " + self.name)


def surface(name):
    skin = name in ("M_Skin", "M_Hands")
    graph = Graph(name, ue.MaterialShadingModel.MSM_SUBSURFACE if skin else None)
    coord = graph.node(ue.MaterialExpressionTextureCoordinate, -1240, -510)
    paint = graph.node(ue.MaterialExpressionTextureSampleParameter2D, -1240, -260,
                       parameter_name="Paint", texture=ue.load_asset("/Engine/EngineResources/DefaultTexture"))
    vertex = graph.node(ue.MaterialExpressionVertexColor, -1240, 110)
    # A single live parameter controls the finish. At zero the first build's
    # material math is retained, including the painted and additive highlights.
    soft = graph.node(ue.MaterialExpressionScalarParameter, -1240, 420,
                      parameter_name="SoftFinish", default_value=1.0)
    detail = dict(HPaint=paint, HCoord=coord, HSoft=soft)
    if skin:
        mask = EYES if name == "M_Skin" else "float eye=0; float iris=0; float2 xy=float2(0,0);\n"
        base = mask + """
float3 color = HPaint.rgb * float3(1.0,.954,.951);
float lum = dot(color,float3(.26,.56,.18));
color=lerp(color,lerp(lum.xxx,color,1.24)*float3(.91,1.10,1.04),iris);
float2 sparkle = (xy-float2(-1.35,-1.1))/float2(.77,.63);
color *= 1-.105*HSoft*(1-eye);
color += float3(.38,.47,.49)*exp(-dot(sparkle,sparkle))*eye*(1-.36*HSoft);
return color * (1.10*HCavity);
"""
        rough = mask + "return lerp(.54+.17*HSoft,.145+.055*HSoft,eye);"
        normal = mask + BUMP + """
float2 curve=float2(xy.x*sign(HCoord.x-.5),xy.y)*float2(.048,.065);
return normalize(float3(lerp(-.29*gradient,curve,eye),1));
"""
        graph.output(graph.custom("Epidermal transmission",
            mask+"return HPaint.rgb*float3(.40,.13,.082)*(1-eye)*(1-.37*HSoft);", **detail), properties.MP_SUBSURFACE_COLOR)
        graph.output(graph.custom("Scattering mask", mask+"return .85+.15*eye;", True,
            HCoord=coord), properties.MP_OPACITY)
        spec = mask+"return lerp(.28-.15*HSoft,.54-.075*HSoft,eye);"
    elif name == "M_Locks":
        base = HAIR + """
float3 color = HPaint.rgb * float3(.87,.85,.86)+float3(.009,.004,.003);
// The texture already contains streaks of light. Roll off the peaks
// without reducing the contrast between the darker locks.
float luma=dot(color,float3(.26,.56,.18));
float hot=max(luma-.019,0);
color *= lerp(1, .48+.52/(1+hot*15), HSoft);
return color*(1.1*HCavity)*(1+(.16*strand+.23*wave)*(1-.48*HSoft));
"""
        rough = HAIR+"""
float variation=.085*wave+.037*strand;
return lerp(clamp(.47+variation,.32,.62),.705+.38*variation,HSoft);
"""
        normal = HAIR+BUMP+"""
float2 contour=-gradient+float2(strand*.17+wave*.125,strand*.029);
return normalize(float3(contour*(1-.53*HSoft),1));
"""
        spec = "return .34-.215*HSoft;"
    else:
        base = WEAVE + """
float3 dye=HPaint.rgb;
float scarlet=saturate((dye.r-dye.g)*6);
dye *= lerp(float3(.97,.99,1.04),float3(1.12,.86,.83),scarlet);
// Compress blue-grey highlights in the wool, preserving the collar,
// trousers, embroidered crest, warm lining and red knit.
float luma=dot(dye,float3(.24,.63,.13));
float wool=smoothstep(.045,.28,(dye.b-dye.r)/(luma+.003));
float hot=max(luma-.009,0);
float3 yarn=lerp(dye,luma.xxx,.16);
yarn *= .42+.58/(1+hot*34);
dye=lerp(dye,yarn,HSoft*wool);
return (dye+float3(.001,.0018,.003))*HCavity*1.1*(1+.075*stitch);
"""
        rough = WEAVE+"""
float original=clamp(HRoughness-.052+.048*stitch,.44,.92);
float brushed=clamp(HRoughness+.075+.014*stitch,.70,.96);
return lerp(original,brushed,HSoft);
"""
        normal = WEAVE+BUMP+"return normalize(float3((-gradient+thread*.095)*(1-.54*HSoft),1));"
        spec = "return .205-.139*HSoft;"
    color = graph.custom("Pigment", base, HCavity=(vertex,"R"), **detail)
    graph.output(color, properties.MP_BASE_COLOR)
    graph.output(graph.custom("Fine relief", normal, **detail), properties.MP_NORMAL)
    graph.output(graph.custom("Roughness", rough, True, HCoord=coord,
                              HSoft=soft, HRoughness=(vertex,"G")), properties.MP_ROUGHNESS)
    graph.output(graph.custom("Reflectance", spec, True, HCoord=coord, HSoft=soft), properties.MP_SPECULAR)
    if skin:
        glow = "return HColor*(.075-.034*HSoft);"
    else:
        glow = "return HColor*(.093+.025*HSoft)+float3(.018,.023,.033)*HRim*(1-HSoft);"
    rim = graph.node(ue.MaterialExpressionFresnel, -1020, 430)
    graph.output(graph.custom("Soft fill", glow, HColor=color, HRim=rim, HSoft=soft), properties.MP_EMISSIVE_COLOR)
    graph.finish()


def glasses():
    wire = Graph("M_Rims")
    grey = wire.node(ue.MaterialExpressionConstant3Vector, -1100, -190,
                     constant=ue.LinearColor(.043, .027, .023, 1.0))
    wire.output(grey, properties.MP_BASE_COLOR)
    for i, (channel, value) in enumerate(((properties.MP_METALLIC,.64),
                                         (properties.MP_ROUGHNESS,.25),
                                         (properties.MP_SPECULAR,.47))):
        wire.output(wire.node(ue.MaterialExpressionConstant,-990,100+i*180,r=value),channel)
    wire.finish()
    glass = Graph("M_Lenses", ue.MaterialShadingModel.MSM_UNLIT, True)
    view = glass.node(ue.MaterialExpressionCameraVectorWS, -1020, -580)
    normal = glass.node(ue.MaterialExpressionPixelNormalWS, -1020, -370)
    glass.output(glass.custom("Lens coating", WINDOW+"return reflection;", True,
                              HView=view, HNormal=normal), properties.MP_OPACITY)
    glass.output(glass.custom("Window reflection",WINDOW+
                 "return float3(.22,.36,.53)+pane*float3(.75,.84,.92);",
                 HView=view,HNormal=normal),properties.MP_EMISSIVE_COLOR)
    glass.finish()


for material in ("M_Uniform", "M_Knit", "M_Skin", "M_Locks", "M_Hands"):
    surface(material)
glasses()
