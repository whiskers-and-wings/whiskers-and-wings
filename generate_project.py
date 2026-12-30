"""Dependency-free declarative Xcode project generator for Whiskers & Wings. Run with Python 3.
Source of truth: this script plus Sources/. Never hand-edit WhiskersAndWings.xcodeproj/project.pbxproj.
"""
from __future__ import annotations

from pathlib import Path
import argparse
import hashlib
import json

MARKETING_VERSION = "0.4.0"


def generate_project(
    root: Path,
    *,
    team_id: str | None = None,
    bundle_id: str = "local.whiskersandwings.app",
    build_number: str = "1",
) -> Path:
    objects: dict[str, str] = {}

    def uid(name: str) -> str:
        return hashlib.sha1(name.encode()).hexdigest()[:24].upper()

    def q(value: str) -> str:
        return json.dumps(str(value))

    def obj(name: str, content: str) -> str:
        key = uid(name)
        objects[key] = content
        return key

    def arr(items: list[str]) -> str:
        return "(" + ",".join(items) + ("," if items else "") + ")"

    core_files: list[str] = []
    core_builds: list[str] = []
    app_files: list[str] = []
    app_builds: list[str] = []
    source_types = {
        ".swift": "sourcecode.swift",
        ".cpp": "sourcecode.cpp.cpp",
        ".c": "sourcecode.c.c",
    }

    def add_sources(subdir: Path, allowed_suffixes: set[str], target_files: list[str], target_builds: list[str]) -> None:
        if not subdir.is_dir():
            return
        for path in sorted(subdir.rglob("*")):
            if not path.is_file() or path.suffix not in allowed_suffixes:
                continue
            rel = str(path.relative_to(root))
            file_ref = obj(
                rel,
                f"isa = PBXFileReference; lastKnownFileType = {source_types[path.suffix]}; "
                f"path = {q(rel)}; sourceTree = SOURCE_ROOT;",
            )
            target_files.append(file_ref)
            target_builds.append(obj("build:" + rel, f"isa = PBXBuildFile; fileRef = {file_ref};"))

    sources_dir = root / "Sources"
    add_sources(sources_dir / "WhiskersCore", {".swift"}, core_files, core_builds)
    add_sources(sources_dir / "WhiskersAndWings", {".swift"}, app_files, app_builds)
    add_sources(sources_dir / "WhiskersAudioDSP", {".c"}, app_files, app_builds)

    ui_test_files: list[str] = []
    ui_test_builds: list[str] = []
    ui_tests_dir = root / "Tests" / "WhiskersUITests"
    if ui_tests_dir.is_dir():
        add_sources(ui_tests_dir, {".swift"}, ui_test_files, ui_test_builds)
    files: list[str] = core_files + app_files + ui_test_files

    resource_builds: list[str] = []
    privacy_path = root / "PrivacyInfo.xcprivacy"
    if privacy_path.is_file():
        privacy_ref = obj(
            "PrivacyInfo.xcprivacy",
            "isa = PBXFileReference; lastKnownFileType = text.xml; "
            "path = PrivacyInfo.xcprivacy; sourceTree = SOURCE_ROOT;",
        )
        files.append(privacy_ref)
        resource_builds.append(
            obj("build:PrivacyInfo.xcprivacy", f"isa = PBXBuildFile; fileRef = {privacy_ref};")
        )

    assets_path = root / "Assets.xcassets"
    if assets_path.is_dir():
        assets_ref = obj(
            "Assets.xcassets",
            "isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; "
            "path = Assets.xcassets; sourceTree = SOURCE_ROOT;",
        )
        files.append(assets_ref)
        resource_builds.append(
            obj("build:Assets.xcassets", f"isa = PBXBuildFile; fileRef = {assets_ref};")
        )

    level_resources_dir = root / "Sources" / "WhiskersCore" / "Resources"
    if level_resources_dir.is_dir():
        for level_path in sorted(level_resources_dir.glob("*.json")):
            rel = str(level_path.relative_to(root))
            level_ref = obj(
                rel,
                "isa = PBXFileReference; lastKnownFileType = text.json; "
                f"path = {q(rel)}; sourceTree = SOURCE_ROOT;",
            )
            files.append(level_ref)
            resource_builds.append(
                obj("build:" + rel, f"isa = PBXBuildFile; fileRef = {level_ref};")
            )

    art_dir = root / "Resources" / "Art"
    if art_dir.is_dir():
        for art_path in sorted(art_dir.glob("*.png")):
            rel = str(art_path.relative_to(root))
            art_ref = obj(
                rel,
                "isa = PBXFileReference; lastKnownFileType = image.png; "
                f"path = {q(rel)}; sourceTree = SOURCE_ROOT;",
            )
            files.append(art_ref)
            resource_builds.append(
                obj("build:" + rel, f"isa = PBXBuildFile; fileRef = {art_ref};")
            )

    core_product = obj(
        "product:WhiskersCore",
        "isa = PBXFileReference; explicitFileType = archive.ar; "
        "includeInIndex = 0; path = libWhiskersCore.a; sourceTree = BUILT_PRODUCTS_DIR;",
    )
    core_link_build = obj(
        "framework:WhiskersCore",
        f"isa = PBXBuildFile; fileRef = {core_product};",
    )
    product = obj(
        "product",
        "isa = PBXFileReference; explicitFileType = wrapper.application; "
        "path = WhiskersAndWings.app; sourceTree = BUILT_PRODUCTS_DIR;",
    )
    product_refs = [core_product, product]
    ui_test_product: str | None = None
    if ui_test_files:
        ui_test_product = obj(
            "product:WhiskersAndWingsUITests",
            "isa = PBXFileReference; explicitFileType = wrapper.cfbundle; "
            "includeInIndex = 0; path = WhiskersAndWingsUITests.xctest; sourceTree = BUILT_PRODUCTS_DIR;",
        )
        product_refs.append(ui_test_product)
    products = obj(
        "products",
        f'isa = PBXGroup; children = {arr(product_refs)}; name = Products; sourceTree = "<group>";',
    )
    root_group = obj(
        "group",
        f'isa = PBXGroup; children = {arr(files + [products])}; sourceTree = "<group>";',
    )

    core_sources_phase = obj(
        "sources:WhiskersCore",
        f"isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; "
        f"files = {arr(core_builds)}; runOnlyForDeploymentPostprocessing = 0;",
    )
    core_frameworks_phase = obj(
        "frameworks:WhiskersCore",
        "isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; "
        "files = (); runOnlyForDeploymentPostprocessing = 0;",
    )

    sources_phase = obj(
        "sources",
        f"isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; "
        f"files = {arr(app_builds)}; runOnlyForDeploymentPostprocessing = 0;",
    )
    frameworks_phase = obj(
        "frameworks",
        f"isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; "
        f"files = {arr([core_link_build])}; runOnlyForDeploymentPostprocessing = 0;",
    )
    resources_phase = obj(
        "resources",
        f"isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; "
        f"files = {arr(resource_builds)}; runOnlyForDeploymentPostprocessing = 0;",
    )

    core_configs: list[str] = []
    target_configs: list[str] = []
    project_configs: list[str] = []
    for conf in ("Debug", "Release"):
        core_settings = {
            "PRODUCT_NAME": "WhiskersCore",
            "PRODUCT_MODULE_NAME": "WhiskersCore",
            "SKIP_INSTALL": "YES",
            "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
            "SDKROOT": "iphoneos",
            "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
            "TARGETED_DEVICE_FAMILY": "1,2",
            "SWIFT_VERSION": "5.0",
            "SWIFT_OPTIMIZATION_LEVEL": "-O" if conf == "Release" else "-Onone",
            "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym" if conf == "Release" else "dwarf",
        }
        if conf == "Debug":
            core_settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "DEBUG"
        core_rendered = " ".join(f"{k} = {q(v)};" for k, v in core_settings.items())
        core_configs.append(
            obj(
                "core:" + conf,
                f"isa = XCBuildConfiguration; buildSettings = {{ {core_rendered} }}; name = {conf};",
            )
        )

        settings = {
            "PRODUCT_NAME": "WhiskersAndWings",
            "PRODUCT_BUNDLE_IDENTIFIER": "$(WHISKERS_APP_BUNDLE_IDENTIFIER)",
            "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
            "SDKROOT": "iphoneos",
            "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
            "TARGETED_DEVICE_FAMILY": "1,2",
            "SWIFT_VERSION": "5.0",
            "GCC_C_LANGUAGE_STANDARD": "c11",
            "SWIFT_INCLUDE_PATHS": '"$(SRCROOT)/Sources/WhiskersAudioDSP/include"',
            "HEADER_SEARCH_PATHS": '"$(SRCROOT)/Sources/WhiskersAudioDSP/include"',
            "INFOPLIST_FILE": "iOS-Info.plist",
            "CODE_SIGN_STYLE": "Automatic",
            "SWIFT_OPTIMIZATION_LEVEL": "-O" if conf == "Release" else "-Onone",
            "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
            "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym" if conf == "Release" else "dwarf",
            "MARKETING_VERSION": MARKETING_VERSION,
            "CURRENT_PROJECT_VERSION": str(build_number),
        }
        if conf == "Debug":
            settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "DEBUG"
        if team_id:
            settings["DEVELOPMENT_TEAM"] = team_id
        if assets_path.is_dir():
            settings["ASSETCATALOG_COMPILER_APPICON_NAME"] = "AppIcon"
        rendered = " ".join(f"{k} = {q(v)};" for k, v in settings.items())
        target_configs.append(
            obj(
                "target:" + conf,
                f"isa = XCBuildConfiguration; buildSettings = {{ {rendered} }}; name = {conf};",
            )
        )
        project_configs.append(
            obj(
                "project:" + conf,
                "isa = XCBuildConfiguration; buildSettings = { "
                f"CLANG_ENABLE_MODULES = YES; WHISKERS_APP_BUNDLE_IDENTIFIER = {q(bundle_id)}; "
                f"}}; name = {conf};",
            )
        )

    core_config_list = obj(
        "coreconfig",
        f"isa = XCConfigurationList; buildConfigurations = {arr(core_configs)}; "
        "defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;",
    )
    target_config_list = obj(
        "targetconfig",
        f"isa = XCConfigurationList; buildConfigurations = {arr(target_configs)}; "
        "defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;",
    )
    project_config_list = obj(
        "projectconfig",
        f"isa = XCConfigurationList; buildConfigurations = {arr(project_configs)}; "
        "defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;",
    )

    project_id = uid("project")

    core_target = obj(
        "target:WhiskersCore",
        f"isa = PBXNativeTarget; buildConfigurationList = {core_config_list}; "
        f"buildPhases = {arr([core_sources_phase, core_frameworks_phase])}; "
        f"buildRules = (); dependencies = (); name = WhiskersCore; productName = WhiskersCore; "
        f'productReference = {core_product}; productType = "com.apple.product-type.library.static";',
    )
    core_proxy = obj(
        "proxy:WhiskersCore",
        f"isa = PBXContainerItemProxy; containerPortal = {project_id}; proxyType = 1; "
        f"remoteGlobalIDString = {core_target}; remoteInfo = WhiskersCore;",
    )
    core_dependency = obj(
        "dep:WhiskersCore",
        f"isa = PBXTargetDependency; target = {core_target}; targetProxy = {core_proxy};",
    )

    target = obj(
        "target",
        f"isa = PBXNativeTarget; buildConfigurationList = {target_config_list}; "
        f"buildPhases = {arr([sources_phase, frameworks_phase, resources_phase])}; "
        f"buildRules = (); dependencies = {arr([core_dependency])}; name = WhiskersAndWings; productName = WhiskersAndWings; "
        f'productReference = {product}; productType = "com.apple.product-type.application";',
    )

    targets_list = [core_target, target]
    target_attributes_entries = ["LastUpgradeCheck = 1600;"]
    ui_test_target: str | None = None
    if ui_test_files and ui_test_product is not None:
        ui_test_sources_phase = obj(
            "sources:WhiskersAndWingsUITests",
            f"isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; "
            f"files = {arr(ui_test_builds)}; runOnlyForDeploymentPostprocessing = 0;",
        )
        ui_test_frameworks_phase = obj(
            "frameworks:WhiskersAndWingsUITests",
            "isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; "
            "files = (); runOnlyForDeploymentPostprocessing = 0;",
        )
        ui_test_resources_phase = obj(
            "resources:WhiskersAndWingsUITests",
            "isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; "
            "files = (); runOnlyForDeploymentPostprocessing = 0;",
        )
        ui_test_configs: list[str] = []
        for conf in ("Debug", "Release"):
            ui_settings = {
                "PRODUCT_NAME": "$(TARGET_NAME)",
                "PRODUCT_BUNDLE_IDENTIFIER": "$(WHISKERS_APP_BUNDLE_IDENTIFIER).uitests",
                "IPHONEOS_DEPLOYMENT_TARGET": "17.0",
                "SDKROOT": "iphoneos",
                "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator",
                "TARGETED_DEVICE_FAMILY": "1,2",
                "SWIFT_VERSION": "5.0",
                "CODE_SIGN_STYLE": "Automatic",
                "GENERATE_INFOPLIST_FILE": "YES",
                "TEST_TARGET_NAME": "WhiskersAndWings",
                "USES_XCTRUNNER": "YES",
                "SWIFT_OPTIMIZATION_LEVEL": "-O" if conf == "Release" else "-Onone",
                "DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym" if conf == "Release" else "dwarf",
            }
            if conf == "Debug":
                ui_settings["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = "DEBUG"
            if team_id:
                ui_settings["DEVELOPMENT_TEAM"] = team_id
            ui_rendered = " ".join(f"{k} = {q(v)};" for k, v in ui_settings.items())
            ui_test_configs.append(
                obj(
                    "uitest:" + conf,
                    f"isa = XCBuildConfiguration; buildSettings = {{ {ui_rendered} }}; name = {conf};",
                )
            )
        ui_test_config_list = obj(
            "uitestconfig",
            f"isa = XCConfigurationList; buildConfigurations = {arr(ui_test_configs)}; "
            "defaultConfigurationIsVisible = 0; defaultConfigurationName = Release;",
        )
        ui_test_proxy = obj(
            "proxy:WhiskersAndWingsForUITests",
            f"isa = PBXContainerItemProxy; containerPortal = {project_id}; proxyType = 1; "
            f"remoteGlobalIDString = {target}; remoteInfo = WhiskersAndWings;",
        )
        ui_test_dependency = obj(
            "dep:WhiskersAndWingsForUITests",
            f"isa = PBXTargetDependency; target = {target}; targetProxy = {ui_test_proxy};",
        )
        ui_test_target = obj(
            "target:WhiskersAndWingsUITests",
            f"isa = PBXNativeTarget; buildConfigurationList = {ui_test_config_list}; "
            f"buildPhases = {arr([ui_test_sources_phase, ui_test_frameworks_phase, ui_test_resources_phase])}; "
            f"buildRules = (); dependencies = {arr([ui_test_dependency])}; "
            f"name = WhiskersAndWingsUITests; productName = WhiskersAndWingsUITests; "
            f'productReference = {ui_test_product}; productType = "com.apple.product-type.bundle.ui-testing";',
        )
        targets_list.append(ui_test_target)
        target_attributes_entries.append(
            f"TargetAttributes = {{ {ui_test_target} = {{ TestTargetID = {target}; }}; }};"
        )

    objects[project_id] = (
        f"isa = PBXProject; attributes = {{ {' '.join(target_attributes_entries)} }}; "
        f"buildConfigurationList = {project_config_list}; "
        'compatibilityVersion = "Xcode 14.0"; developmentRegion = en; '
        "hasScannedForEncodings = 0; knownRegions = (en,Base); "
        f'mainGroup = {root_group}; productRefGroup = {products}; '
        f'projectDirPath = ""; projectRoot = ""; targets = {arr(targets_list)};'
    )

    project_dir = root / "WhiskersAndWings.xcodeproj"
    project_dir.mkdir(exist_ok=True)
    pbxproj = project_dir / "project.pbxproj"
    body = "\n".join(f"{key} = {{ {val} }};" for key, val in objects.items())
    pbxproj.write_text(
        "// !$*UTF8*$!\n"
        "{ archiveVersion = 1; classes = {}; objectVersion = 56; objects = {\n"
        f"{body}\n"
        f"}}; rootObject = {project_id}; }}\n",
        encoding="utf-8",
    )

    schemes_dir = project_dir / "xcshareddata" / "xcschemes"
    schemes_dir.mkdir(parents=True, exist_ok=True)
    ui_test_build_entry = ""
    ui_test_testable_entry = ""
    if ui_test_target is not None:
        ui_test_build_entry = f"""
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "NO"
            buildForProfiling = "NO"
            buildForArchiving = "NO"
            buildForAnalyzing = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ui_test_target}"
               BuildableName = "WhiskersAndWingsUITests.xctest"
               BlueprintName = "WhiskersAndWingsUITests"
               ReferencedContainer = "container:WhiskersAndWings.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>"""
        ui_test_testable_entry = f"""
         <TestableReference
            skipped = "NO">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{ui_test_target}"
               BuildableName = "WhiskersAndWingsUITests.xctest"
               BlueprintName = "WhiskersAndWingsUITests"
               ReferencedContainer = "container:WhiskersAndWings.xcodeproj">
            </BuildableReference>
         </TestableReference>"""
    scheme_xml = f"""<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "{target}"
               BuildableName = "WhiskersAndWings.app"
               BlueprintName = "WhiskersAndWings"
               ReferencedContainer = "container:WhiskersAndWings.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>{ui_test_build_entry}
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES"
      disableMainThreadChecker = "NO">
      <Testables>{ui_test_testable_entry}
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES"
      disableMainThreadChecker = "NO">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target}"
            BuildableName = "WhiskersAndWings.app"
            BlueprintName = "WhiskersAndWings"
            ReferencedContainer = "container:WhiskersAndWings.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "{target}"
            BuildableName = "WhiskersAndWings.app"
            BlueprintName = "WhiskersAndWings"
            ReferencedContainer = "container:WhiskersAndWings.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""
    (schemes_dir / "WhiskersAndWings.xcscheme").write_text(scheme_xml, encoding="utf-8")
    return pbxproj


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parent)
    parser.add_argument("--team-id", default=None, help="Optional Apple Development Team ID")
    parser.add_argument(
        "--bundle-id",
        default="local.whiskersandwings.app",
        help="Default WHISKERS_APP_BUNDLE_IDENTIFIER in the generated project",
    )
    parser.add_argument(
        "--build-number",
        default="1",
        help="CFBundleVersion / CURRENT_PROJECT_VERSION",
    )
    args = parser.parse_args()
    pbxproj = generate_project(
        args.root.resolve(),
        team_id=args.team_id,
        bundle_id=args.bundle_id,
        build_number=args.build_number,
    )
    print(f"Generated {pbxproj.parent.name}")


if __name__ == "__main__":
    main()
