using UnrealBuildTool;

public class HarryComparisonTarget : TargetRules
{
    public HarryComparisonTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Game;
        DefaultBuildSettings = BuildSettingsVersion.Latest;
        IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
        ExtraModuleNames.Add("HarryComparison");
    }
}
