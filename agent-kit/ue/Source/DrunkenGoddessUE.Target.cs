using UnrealBuildTool;
using System.Collections.Generic;

public class DrunkenGoddessUETarget : TargetRules
{
	public DrunkenGoddessUETarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("DrunkenGoddessUE");
	}
}
