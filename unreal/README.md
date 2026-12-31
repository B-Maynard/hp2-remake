# Harry comparison for Windows x64

The separate **Build UE5 Remaster.cmd** launcher builds the portrait test from `HarryStudio/`. It shares the existing prepared media. See [the comparison guide](UE5%20Remaster.txt) for controls and the output folder.

The private ZIP contains a runnable Godot reference and an Unreal Engine 5.9 C++ build kit. It uses the existing Harry remaster and its original PC counterpart. The Unreal project needs a local compile. No retail install, separate Python install or manual asset import is needed.

## Graphics requirements

This build targets DirectX 12 and Shader Model 6 on Windows x64. It omits the older SM5 shader path and disables editor debug view modes for this project. The comparison uses standard lit materials. No changes to the engine installation are required. After changing targets, the first shader build may take several minutes. Steps 2 and 3 print status every 30 seconds while waiting. The shader worker count is system-wide. A zero count can also occur during other work such as packaging.

## First launch

1. Extract the whole ZIP to a short, writable path such as `C:\Harry`. Keep the folders together. You can double-click **Play Godot Reference.cmd** immediately.
2. For Unreal, install **Unreal Engine 5.9** with Windows support from [Epic Games Launcher](https://www.unrealengine.com/download). Run **Set Up Unreal Tools.cmd** to check the Microsoft C++ tools, Windows SDK and .NET Framework SDK. The latter supplies the native files required by Unreal’s SwarmInterface. If any are missing, the helper offers to open Microsoft setup with the missing components selected. See Setup.txt for the manual steps. Epic recommends [Visual Studio 2026 for UE 5.9](https://dev.epicgames.com/documentation/unreal-engine/hardware-and-software-specifications-for-unreal-engine?application_version=5.9).
3. Close any open copy of this project. Double-click **Build and Run Unreal.cmd**. The first run compiles the editor module, converts the two local streams, generates materials, builds the Windows app and cooks shaders. Leave the console open. Material compilation in step 2 needs the graphics renderer. Shader compilation can take a while. If this step fails, check the highlighted error and `Logs\Prepare.log`.
4. The script checks the packaged viewer with rendering disabled, then launches it in a window. Use **Play Unreal.cmd** on subsequent runs. Keep the entire `Output\Windows` directory together if moving the build. Its launcher is `HarryComparison.exe`.

If engine detection fails, create `UnrealPath.txt` next to the launcher. Put the installation directory on one line, for example `D:\Epic Games\UE_5.9`. This folder should contain `Engine`. If packaging stops, check the final console message, `Logs` and `HarryComparison\Saved\Logs`. The script does not install software, change system settings or upload models.

## Compare

Start with both viewers on Idle. In Unreal, press **Home** to freeze at the first frame. **F** zooms to the face. **F8** switches models without changing the pose. Watch the rims of the glasses, the hairline and shadows on the collar. **L** changes the lighting on the same mesh. **3** restores the full pair. In Godot, use **F** for both faces and **Space** to pause. Both use the same source poses and clip timing, with separate lighting and material implementations.

| Unreal control | Action |
| --- | --- |
| 1 / 2 / 3 | Original PC / remaster / both |
| F8 | Swap single models at the same time and angle |
| Left / right | Previous / next animation |
| Space / Home | Toggle pause / pause at the start |
| F / B | Face / rear close-up, selecting the remaster if both are shown |
| Left drag / wheel | Rotate and pan vertically / zoom one model |
| R / L | Reset framing / switch studio and neutral light |
| Tab / Esc | Toggle labels / exit |

This test plays baked mesh animation with dynamic lights. It covers 11 clips, the 954-triangle reference, the 36,346-triangle edit, three HD maps and the masked glasses. It does not include gameplay, dialogue audio, lip sync or an Unreal skeleton. The light toggle helps isolate shading from changes in geometry. The startup check covers loading and playback only. Check visual quality and performance on the target GPU.

## Contents and use

Keep the prepared media and generated builds private. The project code license is in LICENSE. Godot acknowledgments are in Godot Notices.txt. Those licenses do not grant redistribution rights for the character data. The source checkout omits the private media and prebuilt reference. The ZIP includes the required subset under `media/opening-v9` and a standalone Windows reference in `Godot-x64`.
