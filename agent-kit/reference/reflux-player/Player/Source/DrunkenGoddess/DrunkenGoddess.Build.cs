using UnrealBuildTool;
public class DrunkenGoddess : ModuleRules
{
	public DrunkenGoddess(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
		PrivateIncludePathModuleNames.Add("TargetPlatform"); // only for FSoundQualityInfo (the Bink Audio header info)
		PublicDependencyModuleNames.AddRange(new string[] { "Core", "CoreUObject", "Engine", "InputCore", "Json", "JsonUtilities",
			"Slate", "SlateCore", "UMG", "MediaAssets", "Media", "AudioMixer", "ApplicationCore", "RenderCore", "RHI", "AssetRegistry", "MeshDescription", "StaticMeshDescription", "AudioExtensions", "SignalProcessing", "ImageWrapper", "HTTP", "Projects" });
		PublicIncludePaths.Add(ModuleDirectory);
		PrivateDefinitions.Add("LUA_USE_POSIX=1"); // Lua (in Lua/, compiled as C): mkstemp instead of the deprecated tmpnam
		if (Target.Platform == UnrealTargetPlatform.Android)
		{
			PrivateDependencyModuleNames.Add("Launch"); // the Java activity's functions (DGImportHere.cpp)
			AdditionalPropertiesForReceipt.Add("AndroidPlugin", System.IO.Path.Combine(ModuleDirectory, "DrunkenGoddess_UPL.xml"));
		}
	}
}
