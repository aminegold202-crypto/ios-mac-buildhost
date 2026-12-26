using UnrealBuildTool;

public class DrunkenGoddessUE : ModuleRules
{
	public DrunkenGoddessUE(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;

		PublicDependencyModuleNames.AddRange(new string[]
		{
			"Core",
			"CoreUObject",
			"Engine",
			"InputCore",
			"ApplicationCore",
			"Slate",
			"SlateCore",
			"Json",
			"JsonUtilities",
			"RenderCore",
			"RHI",
			"UMG",
			"MediaAssets",
			"Sockets",
			"Networking",
			"HTTP"
		});

		PrivateDependencyModuleNames.AddRange(new string[]
		{
			"Projects"
		});
	}
}
