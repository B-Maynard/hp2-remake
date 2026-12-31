"""Run with UnrealEditor's PythonScript commandlet during the Windows build."""
from pathlib import Path
import runpy
import unreal as ue

root = Path(ue.Paths.convert_relative_path_to_full(ue.Paths.project_dir())).resolve()
runpy.run_path(str(root / "Scripts" / "stage.py"))["export"](
    root.parent / "media" / "opening-v9", root / "Content" / "Playback")

lib = ue.MaterialEditingLibrary
prop = ue.MaterialProperty
assets = ue.EditorAssetLibrary


def build(name, masked):
    path = "/Game/Studio/" + name
    if assets.does_asset_exist(path):
        mat = assets.load_asset(path)
        lib.delete_all_material_expressions(mat)
    else:
        mat = ue.AssetToolsHelpers.get_asset_tools().create_asset(
            name, "/Game/Studio", ue.Material, ue.MaterialFactoryNew())
    if not mat:
        raise RuntimeError("Cannot create " + path)
    mat.set_editor_property("two_sided", True)
    if masked:
        mat.set_editor_property("blend_mode", ue.BlendMode.BLEND_MASKED)
        mat.set_editor_property("opacity_mask_clip_value", 0.58)

    def node(cls, x, y, **fields):
        obj = lib.create_material_expression(mat, cls, x, y)
        for key, val in fields.items():
            obj.set_editor_property(key, val)
        return obj

    def link(src, output, dst, pin):
        if not lib.connect_material_expressions(src, output, dst, pin):
            raise RuntimeError(f"Failed to connect {output} to {pin}")

    def result(src, output, pin):
        if not lib.connect_material_property(src, output, pin):
            raise RuntimeError(f"Failed to set {pin}")

    paint = node(ue.MaterialExpressionTextureSampleParameter2D, -1050, -300,
                 parameter_name="Paint", texture=ue.load_asset("/Engine/EngineResources/DefaultTexture"))
    vertex = node(ue.MaterialExpressionVertexColor, -1070, 110)
    ao = node(ue.MaterialExpressionMultiply, -800, 100, const_b=1.1)
    link(vertex, "R", ao, "A")
    albedo = node(ue.MaterialExpressionMultiply, -500, -160)
    link(paint, "", albedo, "A")
    link(ao, "", albedo, "B")
    result(albedo, "", prop.MP_BASE_COLOR)
    result(vertex, "G", prop.MP_ROUGHNESS)
    result(vertex, "B", prop.MP_SPECULAR)
    # Small diffuse bounce for the dark cloak in the otherwise empty studio.
    bounce = node(ue.MaterialExpressionMultiply, -240, 80, const_b=0.13)
    link(albedo, "", bounce, "A")
    result(bounce, "", prop.MP_EMISSIVE_COLOR)
    if masked:
        result(paint, "A", prop.MP_OPACITY_MASK)
    lib.recompile_material(mat)
    if not assets.save_loaded_asset(mat, only_if_is_dirty=False):
        raise RuntimeError("Could not save " + path)


build("M_Portrait", False)
build("M_Glasses", True)
wall_path = "/Game/Studio/M_Wall"
if assets.does_asset_exist(wall_path):
    wall = assets.load_asset(wall_path)
    lib.delete_all_material_expressions(wall)
else:
    wall = ue.AssetToolsHelpers.get_asset_tools().create_asset(
        "M_Wall", "/Game/Studio", ue.Material, ue.MaterialFactoryNew())
wall.set_editor_property("two_sided", True)
wall.set_editor_property("shading_model", ue.MaterialShadingModel.MSM_UNLIT)
color = lib.create_material_expression(wall, ue.MaterialExpressionVertexColor, -260, 0)
if not lib.connect_material_property(color, "", prop.MP_EMISSIVE_COLOR):
    raise RuntimeError("Cannot connect studio wall")
lib.recompile_material(wall)
if not assets.save_loaded_asset(wall, only_if_is_dirty=False):
    raise RuntimeError("Cannot save studio wall")
runpy.run_path(str(root / "Scripts" / "portrait.py"))
(root / "Saved" / "Prepared.txt").write_text("OK")
ue.log("Harry comparison materials and playback data prepared")
