"""Generate a dependency-free, shared-scheme Xcode project (deterministic IDs) for every file under Mezame/.

Re-run after adding or removing source/resource files:  python Tools/generate_project.py
Bundle resources are flattened into the app bundle, so resource file names must be unique.
"""
from pathlib import Path
import hashlib, json, plistlib

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "Mezame"
PROJECT = ROOT / "MEZAME.xcodeproj"
PROJECT.mkdir(exist_ok=True)
BUNDLE_ID = "com.raitoworks.mezame.wake"


def uid(s): return hashlib.sha1(s.encode()).hexdigest()[:24].upper()
def q(s): return json.dumps(str(s), ensure_ascii=False)


objects = []


def obj(key, body):
    objects.append(f"\t\t{uid(key)} = {{ {body} }};")
    return uid(key)


source_builds, resource_builds = [], []

asset = SRC / "Resources" / "Assets.xcassets"
(asset / "AppIcon.appiconset").mkdir(parents=True, exist_ok=True)
(asset / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2))
(asset / "AppIcon.appiconset" / "Contents.json").write_text(json.dumps(
    {"images": [{"filename": "AppIcon.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
     "info": {"author": "xcode", "version": 1}}, indent=2))
color = asset / "LaunchBackground.colorset"
color.mkdir(exist_ok=True)
(color / "Contents.json").write_text(json.dumps({"colors": [{"idiom": "universal", "color": {"color-space": "srgb",
    "components": {"alpha": "1.000", "red": "0.043", "green": "0.039", "blue": "0.063"}}}],
    "info": {"author": "xcode", "version": 1}}, indent=2))

info = {
    "CFBundleDevelopmentRegion": "$(DEVELOPMENT_LANGUAGE)", "CFBundleDisplayName": "MEZAME",
    "CFBundleExecutable": "$(EXECUTABLE_NAME)", "CFBundleIdentifier": "$(PRODUCT_BUNDLE_IDENTIFIER)",
    "CFBundleInfoDictionaryVersion": "6.0", "CFBundleName": "$(PRODUCT_NAME)",
    "CFBundlePackageType": "APPL", "CFBundleShortVersionString": "$(MARKETING_VERSION)",
    "CFBundleVersion": "$(CURRENT_PROJECT_VERSION)", "LSRequiresIPhoneOS": True,
    "UILaunchScreen": {"UIColorName": "LaunchBackground"}, "UIUserInterfaceStyle": "Dark",
    "UISupportedInterfaceOrientations": ["UIInterfaceOrientationPortrait"],
    "NSAlarmKitUsageDescription": "あなたが決めた時刻に、選んだ目覚めの物語でアラームを鳴らすために使います。",
    "UIAppFonts": sorted(p.name for p in (SRC / "Resources").glob("*.ttf")),
    "NSSupportsLiveActivities": True,
    "ITSAppUsesNonExemptEncryption": False,
    "UIApplicationSceneManifest": {"UIApplicationSupportsMultipleScenes": False},
}
(SRC / "Resources" / "Info.plist").write_bytes(plistlib.dumps(info, sort_keys=False))
privacy = {
    "NSPrivacyTracking": False, "NSPrivacyTrackingDomains": [], "NSPrivacyCollectedDataTypes": [],
    "NSPrivacyAccessedAPITypes": [
        {"NSPrivacyAccessedAPIType": "NSPrivacyAccessedAPICategoryUserDefaults", "NSPrivacyAccessedAPITypeReasons": ["CA92.1"]}],
}
(SRC / "Resources" / "PrivacyInfo.xcprivacy").write_bytes(plistlib.dumps(privacy, sort_keys=False))

TYPES = {".swift": "sourcecode.swift", ".json": "text.json", ".wav": "audio.wav", ".m4a": "file",
         ".plist": "text.plist.xml", ".xcprivacy": "text.xml", ".xcassets": "folder.assetcatalog", ".ttf": "file", ".txt": "text"}


def make_group(path):
    children = []
    for p in sorted(path.iterdir()):
        if p.name.startswith("."):
            continue
        rel = str(p.relative_to(ROOT)).replace("\\", "/")
        if p.is_dir() and p.suffix != ".xcassets":
            children.append(make_group(p))
            continue
        ref = obj("file:" + rel, f"isa = PBXFileReference; lastKnownFileType = {q(TYPES.get(p.suffix, 'file'))}; path = {q(p.name)}; sourceTree = \"<group>\";")
        children.append(ref)
        if p.suffix == ".swift":
            source_builds.append(obj("build:" + rel, f"isa = PBXBuildFile; fileRef = {ref};"))
        elif p.name != "Info.plist":
            resource_builds.append(obj("build:" + rel, f"isa = PBXBuildFile; fileRef = {ref};"))
    grp = str(path.relative_to(ROOT)).replace("\\", "/")
    return obj("group:" + grp, f"isa = PBXGroup; children = ({', '.join(children)}); path = {q(path.name)}; sourceTree = \"<group>\";")


# Reject duplicate resource names: the bundle is flat.
names = [p.name for p in (SRC / "Resources").rglob("*") if p.is_file() and ".xcassets" not in str(p)]
dupes = {n for n in names if names.count(n) > 1}
assert not dupes, f"duplicate resource names: {dupes}"

root_source = make_group(SRC)
app = obj("app", "isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = MEZAME.app; sourceTree = BUILT_PRODUCTS_DIR;")
products = obj("products", f"isa = PBXGroup; children = ({app}); name = Products; sourceTree = \"<group>\";")
main = obj("main", f"isa = PBXGroup; children = ({root_source}, {products}); sourceTree = \"<group>\";")
sources = obj("sources", f"isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = ({', '.join(source_builds)}); runOnlyForDeploymentPostprocessing = 0;")
resources = obj("resources", f"isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = ({', '.join(resource_builds)}); runOnlyForDeploymentPostprocessing = 0;")
frameworks = obj("frameworks", "isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0;")
project_configs, target_configs = [], []
for name in ["Debug", "Release"]:
    shared = {"CLANG_ENABLE_MODULES": "YES", "CLANG_ENABLE_OBJC_ARC": "YES", "SDKROOT": "iphoneos",
              "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "SWIFT_VERSION": "5.0", "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
              "SWIFT_STRICT_CONCURRENCY": "minimal", "SWIFT_OPTIMIZATION_LEVEL": "-Onone" if name == "Debug" else "-O",
              "DEBUG_INFORMATION_FORMAT": "dwarf" if name == "Debug" else "dwarf-with-dsym",
              "GCC_C_LANGUAGE_STANDARD": "gnu17"}
    if name == "Debug":
        shared["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "DEBUG"
        shared["ENABLE_TESTABILITY"] = "YES"

    def settings(d): return " ".join(f"{k} = {q(v)};" for k, v in d.items())
    project_configs.append(obj("projectconfig:" + name, f"isa = XCBuildConfiguration; buildSettings = {{ {settings(shared)} }}; name = {name};"))
    target = {"PRODUCT_BUNDLE_IDENTIFIER": BUNDLE_ID, "PRODUCT_NAME": "$(TARGET_NAME)",
              "INFOPLIST_FILE": "Mezame/Resources/Info.plist", "GENERATE_INFOPLIST_FILE": "NO",
              "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon", "TARGETED_DEVICE_FAMILY": "1",
              "MARKETING_VERSION": "1.0.0", "CURRENT_PROJECT_VERSION": "1", "CODE_SIGN_STYLE": "Automatic",
              "DEVELOPMENT_TEAM": "", "SWIFT_EMIT_LOC_STRINGS": "YES",
              "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @executable_path/Frameworks",
              "OTHER_LDFLAGS": "$(inherited) -weak_framework AlarmKit",
              "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator", "SUPPORTS_MACCATALYST": "NO", "ENABLE_PREVIEWS": "YES"}
    target_configs.append(obj("targetconfig:" + name, f"isa = XCBuildConfiguration; buildSettings = {{ {settings(target)} }}; name = {name};"))
pc = obj("projectconfigs", f"isa = XCConfigurationList; buildConfigurations = ({', '.join(project_configs)}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")
tc = obj("targetconfigs", f"isa = XCConfigurationList; buildConfigurations = ({', '.join(target_configs)}); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;")
target = obj("target", f"isa = PBXNativeTarget; buildConfigurationList = {tc}; buildPhases = ({sources}, {frameworks}, {resources}); buildRules = (); dependencies = (); name = MEZAME; productName = MEZAME; productReference = {app}; productType = \"com.apple.product-type.application\";")
project = obj("project", f"isa = PBXProject; attributes = {{ LastSwiftUpdateCheck = 2600; LastUpgradeCheck = 2600; TargetAttributes = {{ {target} = {{ CreatedOnToolsVersion = 26.0; }}; }}; }}; buildConfigurationList = {pc}; compatibilityVersion = \"Xcode 14.0\"; developmentRegion = ja; hasScannedForEncodings = 0; knownRegions = (ja, en, Base); mainGroup = {main}; productRefGroup = {products}; projectDirPath = \"\"; projectRoot = \"\"; targets = ({target});")
(PROJECT / "project.pbxproj").write_text("// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 56;\n\tobjects = {\n"
                                         + "\n".join(objects) + f"\n\t}};\n\trootObject = {project};\n}}\n", encoding="utf-8")
schemes = PROJECT / "xcshareddata" / "xcschemes"
schemes.mkdir(parents=True, exist_ok=True)
ref = f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="MEZAME.app" BlueprintName="MEZAME" ReferencedContainer="container:MEZAME.xcodeproj"/>'
(schemes / "MEZAME.xcscheme").write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.3">
 <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref}</BuildActionEntry></BuildActionEntries></BuildAction>
 <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables/></TestAction>
 <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></LaunchAction>
 <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></ProfileAction>
 <AnalyzeAction buildConfiguration="Debug"/>
 <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
''', encoding="utf-8")
print("Xcode project:", len(source_builds), "Swift files;", len(resource_builds), "resource entries")
