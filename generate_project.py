"""Dependency-free declarative Xcode project generator for Whiskers & Wings. Run with Python 3.
Source of truth: this script plus Sources/. Never hand-edit WhiskersAndWings.xcodeproj/project.pbxproj.
"""
from __future__ import annotations

from pathlib import Path
import argparse
import hashlib
import json

MARKETING_VERSION = "0.3.0"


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

    files: list[str] = []
    builds: list[str] = []
    source_types = {
        ".swift": "sourcecode.swift",
        ".cpp": "sourcecode.cpp.cpp",
        ".c": "sourcecode.c.c",
    }

    sources_dir = root / "Sources"
    for path in sorted(sources_dir.rglob("*")):
        if not path.is_file() or path.suffix not in source_types:
            continue
        rel = str(path.relative_to(root))
        file_ref = obj(
            rel,
            f"isa = PBXFileReference; lastKnownFileType = {source_types[path.suffix]}; "
            f"path = {q(rel)}; sourceTree = SOURCE_ROOT;",
        )
        files.append(file_ref)
        builds.append(obj("build:" + rel, f"isa = PBXBuildFile; fileRef = {file_ref};"))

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

    product = obj(
        "product",
        "isa = PBXFileReference; explicitFileType = wrapper.application; "
        "path = WhiskersAndWings.app; sourceTree = BUILT_PRODUCTS_DIR;",
    )
    products = obj(
        "products",
        f'isa = PBXGroup; children = {arr([product])}; name = Products; sourceTree = "<group>";',
    )
    root_group = obj(
        "group",
        f'isa = PBXGroup; children = {arr(files + [products])}; sourceTree = "<group>";',
    )

    sources_phase = obj(
        "sources",
        f"isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; "
        f"files = {arr(builds)}; runOnlyForDeploymentPostprocessing = 0;",
    )
    frameworks_phase = obj(
        "frameworks",
        "isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; "
        "files = (); runOnlyForDeploymentPostprocessing = 0;",
    )
    resources_phase = obj(
        "resources",
        f"isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; "
        f"files = {arr(resource_builds)}; runOnlyForDeploymentPostprocessing = 0;",
    )

    target_configs: list[str] = []
    project_configs: list[str] = []
    for conf in ("Debug", "Release"):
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

    target = obj(
        "target",
        f"isa = PBXNativeTarget; buildConfigurationList = {target_config_list}; "
        f"buildPhases = {arr([sources_phase, frameworks_phase, resources_phase])}; "
        f"buildRules = (); dependencies = (); name = WhiskersAndWings; productName = WhiskersAndWings; "
        f'productReference = {product}; productType = "com.apple.product-type.application";',
    )

    project_id = uid("project")
    objects[project_id] = (
        "isa = PBXProject; attributes = { LastUpgradeCheck = 1600; }; "
        f"buildConfigurationList = {project_config_list}; "
        'compatibilityVersion = "Xcode 14.0"; developmentRegion = en; '
        "hasScannedForEncodings = 0; knownRegions = (en,Base); "
        f'mainGroup = {root_group}; productRefGroup = {products}; '
        f'projectDirPath = ""; projectRoot = ""; targets = {arr([target])};'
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
