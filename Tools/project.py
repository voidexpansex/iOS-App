"""Re-create the project deterministically using only Python's standard library."""
import json, plistlib, os
from pathlib import Path
os.chdir(Path(__file__).resolve().parents[1])
base=dict(CFBundleDevelopmentRegion="zh-Hant",CFBundleExecutable="$(EXECUTABLE_NAME)",
          CFBundleIdentifier="$(PRODUCT_BUNDLE_IDENTIFIER)",CFBundleInfoDictionaryVersion="6.0",
          CFBundleName="$(PRODUCT_NAME)", CFBundleShortVersionString="1.0",CFBundleVersion="1")
for name,settings in {
    "App":dict(CFBundlePackageType="APPL",CFBundleDisplayName="晴隙",NSSupportsLiveActivities=True,
        NSLocationWhenInUseUsageDescription="點選「使用目前位置」後，以單次定位取得附近天氣及雷達推估。",
        UILaunchScreen={}, LSRequiresIPhoneOS=True, UIApplicationSceneManifest={"UIApplicationSupportsMultipleScenes":False},
        UISupportedInterfaceOrientations=["UIInterfaceOrientationPortrait"],
        CFBundleURLTypes=[dict(CFBundleURLName="tw.mist.rain",CFBundleURLSchemes=["mist"])]),
    "Rain":dict(CFBundlePackageType="XPC!",CFBundleDisplayName="晴隙降雨",
        NSExtension={"NSExtensionPointIdentifier":"com.apple.widgetkit-extension"})}.items():
    Path("Config",name+".plist").write_bytes(plistlib.dumps(dict(base,**settings)))
Path("Config/PrivacyInfo.xcprivacy").write_bytes(plistlib.dumps(dict(NSPrivacyTracking=False,NSPrivacyTrackingDomains=[],
    NSPrivacyCollectedDataTypes=[],NSPrivacyAccessedAPITypes=[dict(NSPrivacyAccessedAPIType="NSPrivacyAccessedAPICategoryUserDefaults",
    NSPrivacyAccessedAPITypeReasons=["CA92.1"])])))
objects={}
def ID():return f"{len(objects)+1:024X}"
def put(isa,**d):
 k=ID()
 objects[k]=dict(isa=isa,**d)
 return k
def enc(v):
 if isinstance(v,dict):return "{ "+' '.join(f"{k} = {enc(x)};" for k,x in v.items())+" }"
 if isinstance(v,list):return "( "+''.join(enc(i)+", " for i in v)+")"
 if isinstance(v,int) or v in objects:return str(v)
 return json.dumps(v,ensure_ascii=False)
def configs(root,settings):
 rows=[]
 for style in ("Debug","Release"):
  attrs=settings.copy()
  if root:
   attrs.update(SWIFT_OPTIMIZATION_LEVEL="-Onone" if style=="Debug" else "-O",
       ENABLE_TESTABILITY="YES" if style=="Debug" else "NO",GCC_OPTIMIZATION_LEVEL="0" if style=="Debug" else "s",
       SWIFT_ACTIVE_COMPILATION_CONDITIONS="DEBUG" if style=="Debug" else "",
       DEBUG_INFORMATION_FORMAT="dwarf" if style=="Debug" else "dwarf-with-dsym")
  rows.append(put("XCBuildConfiguration",name=style,buildSettings=attrs))
 return put("XCConfigurationList",buildConfigurations=rows,defaultConfigurationIsVisible=0,defaultConfigurationName="Release")
files={}
def ref(name):
 if name not in files:
  t={".swift":"sourcecode.swift",".metal":"sourcecode.metal",".c":"sourcecode.c.c",".h":"sourcecode.c.h",".plist":"text.plist.xml",".json":"text.json",".xcprivacy":"text.xml"}[Path(name).suffix]
  files[name]=put("PBXFileReference",lastKnownFileType=t,path=name,sourceTree="<group>")
 return files[name]
def build(n):return put("PBXBuildFile",fileRef=ref(n))
def phase(kind,items,**attrs):
 return put("PBX"+kind+"BuildPhase",buildActionMask=2147483647,files=items,runOnlyForDeploymentPostprocessing=0,**attrs)
app="Mist"
widget="MistRain"
unit="MistTests"
ui="MistUITests"
spec={app:("app","wrapper.application","application"),widget:("appex","wrapper.app-extension","app-extension"),
 unit:("xctest","wrapper.cfbundle","bundle.unit-test"),ui:("xctest","wrapper.cfbundle","bundle.ui-testing")}
root=put("PBXProject")
products={n:put("PBXFileReference",explicitFileType=t,includeInIndex=0,path=n+"."+ext,sourceTree="BUILT_PRODUCTS_DIR") for n,(ext,t,_) in spec.items()}
targets={n:put("PBXNativeTarget",name=n,productName=n,productReference=products[n],productType="com.apple.product-type."+typ) for n,(_,_,typ) in spec.items()}
def dep(n):
 proxy=put("PBXContainerItemProxy",containerPortal=root,proxyType=1,remoteGlobalIDString=targets[n],remoteInfo=n)
 return put("PBXTargetDependency",target=targets[n],targetProxy=proxy)
for n in targets:
 settings=dict(PRODUCT_NAME="$(TARGET_NAME)",CODE_SIGN_STYLE="Automatic",
   PRODUCT_BUNDLE_IDENTIFIER="tw.mist.personal"+("" if n==app else "."+n),
   LD_RUNPATH_SEARCH_PATHS=["$(inherited)","@executable_path/Frameworks"])
 resources=[]
 extra=[]
 deps=[]
 if n==app:
  sources=[str(s) for s in sorted(Path("Sources/Mist").glob("*.swift"))]+["Engine/MistRadar.c","Engine/Sky.metal","Design/Directions.swift"]
  resources=["Config/PrivacyInfo.xcprivacy"]
  settings.update(SWIFT_OBJC_BRIDGING_HEADER="Engine/MistRadar.h",INFOPLIST_FILE="Config/App.plist",ENABLE_PREVIEWS="YES")
  embed=put("PBXBuildFile",fileRef=products[widget],settings={"ATTRIBUTES":["RemoveHeadersOnCopy"]})
  extra=[phase("CopyFiles",[embed],dstPath="",dstSubfolderSpec=13,name="Embed App Extensions")]
  deps=[dep(widget)]
 elif n==widget:
  sources=["Sources/Mist/RainActivity.swift","Widgets/RainWidget.swift"]
  settings.update(APPLICATION_EXTENSION_API_ONLY="YES",SKIP_INSTALL="YES",INFOPLIST_FILE="Config/Rain.plist")
  settings['LD_RUNPATH_SEARCH_PATHS'].append("@executable_path/../../Frameworks")
 else:
  deps=[dep(app)]
  settings.update(GENERATE_INFOPLIST_FILE="YES")
  if n==unit:
   sources=["Tests/MistTests.swift"]
   resources=["Samples/OpenMeteo.json"]
   settings.update(TEST_HOST="$(BUILT_PRODUCTS_DIR)/Mist.app/Mist",BUNDLE_LOADER="$(TEST_HOST)")
  else:
   sources=["UITests/MistUITests.swift"]
   settings.update(TEST_TARGET_NAME=app)
 phases=[phase("Sources",list(map(build,sources))),phase("Frameworks",[]),phase("Resources",list(map(build,resources)))]+extra
 objects[targets[n]].update(buildConfigurationList=configs(False,settings),buildPhases=phases,buildRules=[],dependencies=deps)
for file in ("Engine/MistRadar.h","Config/App.plist","Config/Rain.plist"):ref(file)
group=put("PBXGroup",name="Products",children=list(products.values()),sourceTree="<group>")
dirs=sorted(set(n.split("/")[0] for n in files))
sections=[put("PBXGroup",name=d,children=[files[k] for k in files if k.startswith(d+"/")],sourceTree="<group>") for d in dirs]
main=put("PBXGroup",children=sections+[group],sourceTree="<group>")
cfg=configs(True,dict(CLANG_ENABLE_MODULES="YES",CLANG_ENABLE_OBJC_ARC="YES",IPHONEOS_DEPLOYMENT_TARGET="26.0",
    SWIFT_VERSION="5.0",SWIFT_STRICT_CONCURRENCY="minimal",SWIFT_EMIT_LOC_STRINGS="YES",
    TARGETED_DEVICE_FAMILY="1",SDKROOT="iphoneos",SUPPORTED_PLATFORMS="iphoneos iphonesimulator",
    SUPPORTS_MACCATALYST="NO",SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD="NO",GCC_C_LANGUAGE_STANDARD="c11"))
objects[root].update(attributes=dict(BuildIndependentTargetsInParallel="YES",LastSwiftUpdateCheck="2600",LastUpgradeCheck="2600"),
 buildConfigurationList=cfg,compatibilityVersion="Xcode 14.0",developmentRegion="zh-Hant",hasScannedForEncodings=0,knownRegions=["zh-Hant","Base"],
 mainGroup=main,productRefGroup=group,projectDirPath="",projectRoot="",targets=list(targets.values()))
project=Path('Mist.xcodeproj')
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n{\n archiveVersion = 1;\n classes = {};\n objectVersion = 56;\n objects = {\n'+
  ''.join(f"  {k} = {enc(v)};\n" for k,v in objects.items())+' };\n rootObject = '+root+';\n}\n')
def run(n):
 return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{targets[n]}" BuildableName="{n}.{spec[n][0]}" BlueprintName="{n}" ReferencedContainer="container:Mist.xcodeproj"/>'
tests=''.join('<TestableReference skipped="NO">'+run(name)+'</TestableReference>' for name in (unit,ui))
scheme=f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.7">
 <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
 <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{run(app)}</BuildActionEntry>
 </BuildActionEntries></BuildAction>
 <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables>{tests}</Testables></TestAction>
 <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{run(app)}</BuildableProductRunnable></LaunchAction>
 <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES"><BuildableProductRunnable runnableDebuggingMode="0">{run(app)}</BuildableProductRunnable></ProfileAction>
 <AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>'''
(project/'xcshareddata/xcschemes/Mist.xcscheme').write_text(scheme+'\n')
