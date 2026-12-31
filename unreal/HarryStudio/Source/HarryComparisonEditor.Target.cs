using UnrealBuildTool;

public class HarryComparisonEditorTarget : TargetRules
{
    public HarryComparisonEditorTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.Latest;
        IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
        ExtraModuleNames.Add("HarryComparison");
    }
}
