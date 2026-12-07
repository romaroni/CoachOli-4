from pathlib import Path
import hashlib, json, plistlib, xml.etree.ElementTree as ET
root=Path(__file__).resolve().parents[1]
# Keep phone and Watch release metadata synchronized for every release.
RELEASE_VERSION = '0.14.0'
RELEASE_BUILD = '24'
project=root/'Stride.xcodeproj'; project.mkdir(exist_ok=True)
objects={}
def identifier(name): return hashlib.sha1(name.encode()).hexdigest()[:24].upper()
def add(object_key, **properties):
    key=identifier(object_key); objects[key]=properties; return key
source_builds=[]
source_refs={}
groups=[]
for folder in ['Core','Services','UI']:
    children=[]
    for file in sorted((root/'Stride'/folder).glob('*.swift')):
        ref=add('file:'+folder+'/'+file.name,isa='PBXFileReference',lastKnownFileType='sourcecode.swift',path=file.name,sourceTree='<group>')
        source_refs[folder+"/"+file.name]=ref
        children.append(ref)
        source_builds.append(add('build:'+folder+'/'+file.name,isa='PBXBuildFile',fileRef=ref))
    groups.append(add('group:'+folder,isa='PBXGroup',children=children,path=folder,sourceTree='<group>'))
appref=add('app-file',isa='PBXFileReference',lastKnownFileType='sourcecode.swift',path='StrideApp.swift',sourceTree='<group>')
source_builds.append(add('app-build',isa='PBXBuildFile',fileRef=appref))
extras=[]
for path,kind in [('Info.plist','text.plist.xml'),('Stride.entitlements','text.plist.entitlements'),('Assets.xcassets','folder.assetcatalog')]:
    extras.append(add('extra:'+path,isa='PBXFileReference',lastKnownFileType=kind,path=path,sourceTree='<group>'))
resources=[add('assets-build',isa='PBXBuildFile',fileRef=extras[-1])]
appgroup=add('app-group',isa='PBXGroup',children=[appref]+groups+extras,path='Stride',sourceTree='<group>')
product=add('product',isa='PBXFileReference',explicitFileType='wrapper.application',includeInIndex=0,path='Stride.app',sourceTree='BUILT_PRODUCTS_DIR')
watch_children=[]
watch_builds=[]
for file in sorted((root/'WatchApp').glob('*.swift')):
    ref=add('watch-file:'+file.name,isa='PBXFileReference',lastKnownFileType='sourcecode.swift',path=file.name,sourceTree='<group>')
    watch_children.append(ref)
    watch_builds.append(add('watch-build:'+file.name,isa='PBXBuildFile',fileRef=ref))
watch_builds.append(add('watch-shared-protocol',isa='PBXBuildFile',fileRef=source_refs['Core/WatchProtocol.swift']))
watch_builds.append(add('watch-shared-heart-rate',isa='PBXBuildFile',fileRef=source_refs['Core/HeartRateTransfer.swift']))
watch_assets=add('watch-assets',isa='PBXFileReference',lastKnownFileType='folder.assetcatalog',path='Assets.xcassets',sourceTree='<group>')
watch_info=add('watch-info',isa='PBXFileReference',lastKnownFileType='text.plist.xml',path='Info.plist',sourceTree='<group>')
watch_entitlements=add('watch-entitlements',isa='PBXFileReference',lastKnownFileType='text.plist.entitlements',path='StrideWatch.entitlements',sourceTree='<group>')
watch_group=add('watch-group',isa='PBXGroup',children=watch_children+[watch_assets,watch_info,watch_entitlements],path='WatchApp',sourceTree='<group>')
watch_product=add('watch-product',isa='PBXFileReference',explicitFileType='wrapper.application',includeInIndex=0,path='StrideWatch.app',sourceTree='BUILT_PRODUCTS_DIR')
config=add('config-file',isa='PBXFileReference',lastKnownFileType='text.xcconfig',path='Config.xcconfig',sourceTree='<group>')
products=add('products',isa='PBXGroup',children=[product,watch_product],name='Products',sourceTree='<group>')
main=add('main',isa='PBXGroup',children=[appgroup,watch_group,config,products],sourceTree='<group>')
watch_phases=[add('watch-sources',isa='PBXSourcesBuildPhase',buildActionMask=2147483647,files=watch_builds,runOnlyForDeploymentPostprocessing=0),add('watch-frameworks',isa='PBXFrameworksBuildPhase',buildActionMask=2147483647,files=[],runOnlyForDeploymentPostprocessing=0),add('watch-resources',isa='PBXResourcesBuildPhase',buildActionMask=2147483647,files=[add('watch-assets-build',isa='PBXBuildFile',fileRef=watch_assets)],runOnlyForDeploymentPostprocessing=0)]
embed_file=add('embed-watch-file',isa='PBXBuildFile',fileRef=watch_product,settings={'ATTRIBUTES':['RemoveHeadersOnCopy']})
embed_phase=add('embed-watch',isa='PBXCopyFilesBuildPhase',buildActionMask=2147483647,dstPath='$(CONTENTS_FOLDER_PATH)/Watch',dstSubfolderSpec=16,files=[embed_file],name='Embed Watch Content',runOnlyForDeploymentPostprocessing=0)
phases=[add('sources',isa='PBXSourcesBuildPhase',buildActionMask=2147483647,files=source_builds,runOnlyForDeploymentPostprocessing=0),add('frameworks',isa='PBXFrameworksBuildPhase',buildActionMask=2147483647,files=[],runOnlyForDeploymentPostprocessing=0),add('resources',isa='PBXResourcesBuildPhase',buildActionMask=2147483647,files=resources,runOnlyForDeploymentPostprocessing=0),embed_phase]
pconfigs=[]; tconfigs=[]; wconfigs=[]
for name in ['Debug','Release']:
    pconfigs.append(add('project:'+name,isa='XCBuildConfiguration',name=name,baseConfigurationReference=config,buildSettings={'SDKROOT':'iphoneos','IPHONEOS_DEPLOYMENT_TARGET':'26.0','SWIFT_VERSION':'5.0','CLANG_ENABLE_MODULES':'YES','SWIFT_STRICT_CONCURRENCY':'minimal','SWIFT_OPTIMIZATION_LEVEL':'-Onone' if name=='Debug' else '-O'}))
    tconfigs.append(add('target:'+name,isa='XCBuildConfiguration',name=name,buildSettings={'CODE_SIGN_STYLE':'Automatic','INFOPLIST_KEY_LSApplicationCategoryType':'public.app-category.healthcare-fitness','CODE_SIGN_ENTITLEMENTS':'Stride/Stride.entitlements','GENERATE_INFOPLIST_FILE':'NO','INFOPLIST_FILE':'Stride/Info.plist','PRODUCT_BUNDLE_IDENTIFIER':'$(STRIDE_BUNDLE_IDENTIFIER)','PRODUCT_NAME':'$(TARGET_NAME)','TARGETED_DEVICE_FAMILY':'1','SWIFT_VERSION':'5.0','CURRENT_PROJECT_VERSION':RELEASE_BUILD,'MARKETING_VERSION':RELEASE_VERSION,'INFOPLIST_KEY_CFBundleDisplayName':'Coach Oli','ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon','SWIFT_INCLUDE_PATHS':'$(SRCROOT)/Support/CZlib','OTHER_LDFLAGS':'$(inherited) -lz','LD_RUNPATH_SEARCH_PATHS':'$(inherited) @executable_path/Frameworks'}))
    wconfigs.append(add('watch-target:'+name,isa='XCBuildConfiguration',name=name,buildSettings={'CODE_SIGN_ENTITLEMENTS':'WatchApp/StrideWatch.entitlements','SDKROOT':'watchos','WATCHOS_DEPLOYMENT_TARGET':'11.0','CODE_SIGN_STYLE':'Automatic','GENERATE_INFOPLIST_FILE':'NO','INFOPLIST_FILE':'WatchApp/Info.plist','PRODUCT_BUNDLE_IDENTIFIER':'$(STRIDE_BUNDLE_IDENTIFIER).watchkitapp','PRODUCT_NAME':'$(TARGET_NAME)','TARGETED_DEVICE_FAMILY':'4','SUPPORTED_PLATFORMS':'watchos watchsimulator','SWIFT_VERSION':'5.0','CURRENT_PROJECT_VERSION':RELEASE_BUILD,'MARKETING_VERSION':RELEASE_VERSION,'INFOPLIST_KEY_CFBundleDisplayName':'Coach Oli','ASSETCATALOG_COMPILER_APPICON_NAME':'AppIcon','SKIP_INSTALL':'YES','LD_RUNPATH_SEARCH_PATHS':'$(inherited) @executable_path/Frameworks'}))
# ActivityKit needs an embedded WidgetKit extension, with shared attributes compiled in both.
widget_ref=add('widget-file',isa='PBXFileReference',lastKnownFileType='sourcecode.swift',path='StrideLiveActivity.swift',sourceTree='<group>')
widget_info=add('widget-info',isa='PBXFileReference',lastKnownFileType='text.plist.xml',path='Info.plist',sourceTree='<group>')
widget_group=add('widget-group',isa='PBXGroup',children=[widget_ref,widget_info],path='LiveActivity',sourceTree='<group>')
objects[main]['children'].append(widget_group)
widget_product=add('widget-product',isa='PBXFileReference',explicitFileType='wrapper.app-extension',includeInIndex=0,path='StrideLiveActivity.appex',sourceTree='BUILT_PRODUCTS_DIR')
objects[products]['children'].append(widget_product)
widget_sources=[add('widget-code-build',isa='PBXBuildFile',fileRef=widget_ref),add('widget-shared-build',isa='PBXBuildFile',fileRef=source_refs['Services/RunActivityAttributes.swift'])]
widget_phases=[add('widget-sources',isa='PBXSourcesBuildPhase',buildActionMask=2147483647,files=widget_sources,runOnlyForDeploymentPostprocessing=0),add('widget-frameworks',isa='PBXFrameworksBuildPhase',buildActionMask=2147483647,files=[],runOnlyForDeploymentPostprocessing=0),add('widget-resources',isa='PBXResourcesBuildPhase',buildActionMask=2147483647,files=[],runOnlyForDeploymentPostprocessing=0)]
widget_configs=[]
for name in ['Debug','Release']:
    widget_configs.append(add('widget-config:'+name,isa='XCBuildConfiguration',name=name,buildSettings={'SDKROOT':'iphoneos','SUPPORTED_PLATFORMS':'iphoneos iphonesimulator','IPHONEOS_DEPLOYMENT_TARGET':'26.0','CODE_SIGN_STYLE':'Automatic','GENERATE_INFOPLIST_FILE':'NO','INFOPLIST_FILE':'LiveActivity/Info.plist','PRODUCT_BUNDLE_IDENTIFIER':'$(STRIDE_BUNDLE_IDENTIFIER).liveactivity','PRODUCT_NAME':'$(TARGET_NAME)','TARGETED_DEVICE_FAMILY':'1','SWIFT_VERSION':'5.0','CURRENT_PROJECT_VERSION':RELEASE_BUILD,'MARKETING_VERSION':RELEASE_VERSION,'INFOPLIST_KEY_CFBundleDisplayName':'Coach Oli Run','APPLICATION_EXTENSION_API_ONLY':'YES','SKIP_INSTALL':'YES','LD_RUNPATH_SEARCH_PATHS':'$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks'}))
widget_config_list=add('widget-config-list',isa='XCConfigurationList',buildConfigurations=widget_configs,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
widget_target=add('widget-target',isa='PBXNativeTarget',buildConfigurationList=widget_config_list,buildPhases=widget_phases,buildRules=[],dependencies=[],name='StrideLiveActivity',productName='StrideLiveActivity',productReference=widget_product,productType='com.apple.product-type.app-extension')
widget_embed_file=add('widget-embed-file',isa='PBXBuildFile',fileRef=widget_product,settings={'ATTRIBUTES':['CodeSignOnCopy','RemoveHeadersOnCopy']})
phases.append(add('widget-embed-phase',isa='PBXCopyFilesBuildPhase',buildActionMask=2147483647,dstPath='',dstSubfolderSpec=13,files=[widget_embed_file],name='Embed App Extensions',runOnlyForDeploymentPostprocessing=0))
widget_proxy=add('widget-proxy',isa='PBXContainerItemProxy',containerPortal=identifier('project'),proxyType=1,remoteGlobalIDString=widget_target,remoteInfo='StrideLiveActivity')
widget_dependency=add('widget-dependency',isa='PBXTargetDependency',target=widget_target,targetProxy=widget_proxy)

pc=add('project-config-list',isa='XCConfigurationList',buildConfigurations=pconfigs,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
tc=add('target-config-list',isa='XCConfigurationList',buildConfigurations=tconfigs,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
wc=add('watch-config-list',isa='XCConfigurationList',buildConfigurations=wconfigs,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
watch_target=add('watch-target',isa='PBXNativeTarget',buildConfigurationList=wc,buildPhases=watch_phases,buildRules=[],dependencies=[],name='StrideWatch',productName='StrideWatch',productReference=watch_product,productType='com.apple.product-type.application')
proxy=add('watch-proxy',isa='PBXContainerItemProxy',containerPortal=identifier('project'),proxyType=1,remoteGlobalIDString=watch_target,remoteInfo='StrideWatch')
dependency=add('watch-dependency',isa='PBXTargetDependency',target=watch_target,targetProxy=proxy)
target=add('target',isa='PBXNativeTarget',buildConfigurationList=tc,buildPhases=phases,buildRules=[],dependencies=[dependency,widget_dependency],name='Stride',productName='Stride',productReference=product,productType='com.apple.product-type.application')
proj=add('project',isa='PBXProject',attributes={'LastUpgradeCheck':'2600','TargetAttributes':{target:{'SystemCapabilities':{'com.apple.HealthKit':{'enabled':1}}},watch_target:{'SystemCapabilities':{'com.apple.HealthKit':{'enabled':1}}}}},buildConfigurationList=pc,compatibilityVersion='Xcode 14.0',developmentRegion='en',hasScannedForEncodings=0,knownRegions=['en','Base'],mainGroup=main,productRefGroup=products,projectDirPath='',projectRoot='',targets=[target,watch_target,widget_target])
def render(value,level=0):
    indent='  '*level
    if isinstance(value,dict): return '{\n'+''.join('  '*(level+1)+json.dumps(str(k))+' = '+render(v,level+1)+';\n' for k,v in value.items())+indent+'}'
    if isinstance(value,list): return '('+', '.join(render(v,level) for v in value)+')'
    if isinstance(value,int): return str(value)
    return json.dumps(value)
(project/'project.pbxproj').write_text('// !$*UTF8*$!\n'+render({'archiveVersion':1,'classes':{},'objectVersion':56,'objects':objects,'rootObject':proj})+'\n')
scheme_dir=project/'xcshareddata/xcschemes'; scheme_dir.mkdir(parents=True,exist_ok=True)
ref=f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="Stride.app" BlueprintName="Stride" ReferencedContainer="container:Stride.xcodeproj"/>'
(scheme_dir/'Stride.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.3">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref}</BuildActionEntry></BuildActionEntries></BuildAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" useCustomWorkingDirectory="NO"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>''')
info={'UIUserInterfaceStyle':'Dark','NSHealthClinicalHealthRecordsShareUsageDescription':'Clinical records are accessed only if you choose a future clinical-record feature. Running sessions do not request or read clinical records.','NSSupportsLiveActivities':True,'CFBundleURLTypes':[{'CFBundleURLName':'Stride run','CFBundleURLSchemes':['stride']}],'LSApplicationCategoryType':'public.app-category.healthcare-fitness','CFBundleDisplayName':'Coach Oli','CFBundleExecutable':'$(EXECUTABLE_NAME)','CFBundleIdentifier':'$(PRODUCT_BUNDLE_IDENTIFIER)','CFBundleName':'$(PRODUCT_NAME)','CFBundlePackageType':'APPL','CFBundleShortVersionString':'$(MARKETING_VERSION)','CFBundleVersion':'$(CURRENT_PROJECT_VERSION)','LSRequiresIPhoneOS':True,'UILaunchScreen':{},'UISupportedInterfaceOrientations':['UIInterfaceOrientationPortrait'],'UIBackgroundModes':['audio','location'],'NSLocationWhenInUseUsageDescription':'Record your outdoor GPS route and distance, and deliver interval guidance while the screen is locked.','NSMotionUsageDescription':'Estimate treadmill distance from the movement of your iPhone. You can also enter distance manually.','NSHealthShareUsageDescription':'Read running and walking workouts, distance and heart rate to recover your history and show training trends.','NSHealthUpdateUsageDescription':'Run indoor and outdoor workouts, and save runs and measured heart rate to Apple Health when you choose.'}
(root/'Stride/Info.plist').write_bytes(plistlib.dumps(info))
(root/'Stride/Stride.entitlements').write_bytes(plistlib.dumps({'com.apple.developer.healthkit':True,'com.apple.developer.healthkit.background-delivery':True,'com.apple.developer.healthkit.access':['health-records']}))
assets=root/'Stride/Assets.xcassets'; assets.mkdir(exist_ok=True)
(assets/'Contents.json').write_text(json.dumps({'info':{'author':'xcode','version':1}}))
icon=assets/'AppIcon.appiconset';icon.mkdir(exist_ok=True)
# App Store icon dimensions are a technical export of the approved portrait.
import subprocess
subprocess.run(['magick',str(root/'Design/OliviaIcon-master.png'),'-resize','1024x1024!','-alpha','off',str(icon/'AppIcon.png')],check=True)
(icon/'Contents.json').write_text(json.dumps({'images':[{'filename':'AppIcon.png','idiom':'universal','platform':'ios','size':'1024x1024'}],'info':{'author':'xcode','version':1}},indent=2))
print(f'Generated Stride.xcodeproj with {len(source_builds)} Swift sources, app icon and HealthKit configuration.')

# Functional paired Watch app, installed as embedded content of Stride.
watch_plist={'WKBackgroundModes':['workout-processing'],'NSHealthShareUsageDescription':'Show your live heart rate on the Watch during a Stride run.','NSHealthUpdateUsageDescription':'Start a sensor-only workout to measure heart rate. The Watch does not save a duplicate workout; your iPhone saves the run.','CFBundleDisplayName':'Coach Oli','CFBundleExecutable':'$(EXECUTABLE_NAME)','CFBundleIdentifier':'$(PRODUCT_BUNDLE_IDENTIFIER)','CFBundleName':'$(PRODUCT_NAME)','CFBundlePackageType':'APPL','CFBundleShortVersionString':'$(MARKETING_VERSION)','CFBundleVersion':'$(CURRENT_PROJECT_VERSION)','WKApplication':True,'WKCompanionAppBundleIdentifier':'$(STRIDE_BUNDLE_IDENTIFIER)','WKRunsIndependentlyOfCompanionApp':False}
(root/'WatchApp/Info.plist').write_bytes(plistlib.dumps(watch_plist))
(root/'WatchApp/StrideWatch.entitlements').write_bytes(plistlib.dumps({'com.apple.developer.healthkit':True,'com.apple.developer.healthkit.background-delivery':True}))
watch_icon=root/'WatchApp/Assets.xcassets/AppIcon.appiconset';watch_icon.mkdir(exist_ok=True)
import shutil
shutil.copyfile(icon/'AppIcon.png',watch_icon/'AppIcon.png')
(watch_icon/'Contents.json').write_text(json.dumps({'images':[{'filename':'AppIcon.png','idiom':'universal','platform':'watchos','size':'1024x1024'}],'info':{'author':'xcode','version':1}},indent=2))
watch_ref=f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{watch_target}" BuildableName="StrideWatch.app" BlueprintName="StrideWatch" ReferencedContainer="container:Stride.xcodeproj"/>'
(scheme_dir/'StrideWatch.xcscheme').write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="2600" version="1.3"><BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{watch_ref}</BuildActionEntry></BuildActionEntries></BuildAction><LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO"><BuildableProductRunnable runnableDebuggingMode="0">{watch_ref}</BuildableProductRunnable></LaunchAction><AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/></Scheme>''')
print('Added functional StrideWatch companion, shared wire protocol, embedded Watch content and shared bundle configuration.')

widget_plist={'CFBundleDisplayName':'Coach Oli Run','CFBundleExecutable':'$(EXECUTABLE_NAME)','CFBundleIdentifier':'$(PRODUCT_BUNDLE_IDENTIFIER)','CFBundleName':'$(PRODUCT_NAME)','CFBundlePackageType':'XPC!','CFBundleShortVersionString':'$(MARKETING_VERSION)','CFBundleVersion':'$(CURRENT_PROJECT_VERSION)','NSExtension':{'NSExtensionPointIdentifier':'com.apple.widgetkit-extension'}}
(root/'LiveActivity/Info.plist').write_bytes(plistlib.dumps(widget_plist))
print('Added embedded StrideLiveActivity extension with shared ActivityKit attributes.')
