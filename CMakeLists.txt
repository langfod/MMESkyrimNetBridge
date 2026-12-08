cmake_minimum_required(VERSION 3.25)

project(
    MMEExtensions
    VERSION 0.5.0
    DESCRIPTION "Native lifecycle bridge for MME Extensions"
    LANGUAGES CXX
)



# Define BUILD_ROOT for external dependency builds shared across all presets
# Use the top-level build directory to ensure external deps are built once and reused
set(BUILD_ROOT "${CMAKE_SOURCE_DIR}/build")

list(APPEND CMAKE_MODULE_PATH "${PROJECT_SOURCE_DIR}/cmake")
include(CompilerFlags)

find_package(directxtk CONFIG REQUIRED) # needed for commonlib
find_package(CommonLibSSE CONFIG REQUIRED)
find_package(nlohmann_json CONFIG REQUIRED)
# OAR condition API sources come from the oar-api overlay port (cmake/vcpkg-ports/oar-api).
find_path(OAR_API_INCLUDE_DIR oar-api/OpenAnimationReplacerAPI-Conditions.h REQUIRED)

include_directories(${CMAKE_SOURCE_DIR}/include)
include_directories(${CMAKE_BINARY_DIR}/include)
include_directories(${CMAKE_SOURCE_DIR}/src)

# Address Library-based NG builds can support SE, AE, and VR in one DLL
add_commonlibsse_plugin(
    ${PROJECT_NAME}
    NAME "MMEExtensions"
    AUTHOR "MMEAlert contributors"
    VERSION ${PROJECT_VERSION}
    USE_ADDRESS_LIBRARY
    MINIMUM_SKSE_VERSION "2.0.1.04"
    SOURCES
    src/ActorPreparation.cpp
    src/MilkFullnessState.cpp
    src/MilkIdleConditions.cpp
    src/OARConditionAPI.cpp
    src/MovementSoundPlayback.cpp
    src/Plugin.cpp
    src/NarrationStore.cpp
    src/LockProtection.cpp
    src/DwemerAttachmentRegistry.cpp
    src/ActorNatives.cpp
    src/ActorPromptRefresh.cpp
    src/ArousalNatives.cpp
    src/DungeonChestEvents.cpp
    src/FormNatives.cpp
    src/LifecycleEvents.cpp
    src/LocalizationNatives.cpp
    src/MaidBodyMorphs.cpp
    src/SocialVenues.cpp
)

target_compile_features(${PROJECT_NAME} PRIVATE cxx_std_23)
target_precompile_headers(${PROJECT_NAME} PRIVATE include/PCH.h)
target_compile_definitions(${PROJECT_NAME} PRIVATE SPDLOG_ACTIVE_LEVEL=SPDLOG_LEVEL_TRACE)
enable_lto_for_target(${PROJECT_NAME})

target_link_libraries(${PROJECT_NAME} PRIVATE CommonLibSSE::CommonLibSSE)
target_link_libraries(${PROJECT_NAME} PRIVATE nlohmann_json::nlohmann_json)
target_link_libraries(${PROJECT_NAME} PRIVATE bcrypt)
target_include_directories(${PROJECT_NAME} PRIVATE ${OAR_API_INCLUDE_DIR})

if(MSVC)
    target_compile_options(${PROJECT_NAME} PRIVATE /permissive- /Zc:preprocessor /W4 /WX)
endif()

# Put the finished DLL directly in a Skyrim/Vortex-compatible folder tree.
set_target_properties(
    ${PROJECT_NAME}
    PROPERTIES
        OUTPUT_NAME "MMEExtensions"
        RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/package/SKSE/Plugins"
)

# OAR's unmodified API (from the oar-api port) instantiates CommonLib's string_view -> BSString bridge.
# The API descriptions are bounded literals; limit this upstream narrowing warning
# exception to these two interface consumers, preserving /W4 /WX elsewhere.
if(MSVC)
    set_source_files_properties(src/OARConditionAPI.cpp src/MilkIdleConditions.cpp PROPERTIES COMPILE_OPTIONS "/wd4267")
endif()
