using UnrealBuildTool;
using System.Collections.Generic;

public class DrunkenGoddessUEEditorTarget : TargetRules
{
	public DrunkenGoddessUEEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("DrunkenGoddessUE");
	}
}
