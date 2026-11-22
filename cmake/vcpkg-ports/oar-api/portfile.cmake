# Open Animation Replacer's API sources are meant to be copied into the plugins that use them
# ("For modders: Copy this file into your own project"). This port does that copy at install time so the
# exact upstream version is pinned here instead of vendored in the repository.
#
# To update: pick a commit from https://github.com/ersh1/OpenAnimationReplacer/commits/main/src/API,
# set REF, set SHA512 to the hash vcpkg reports for the mismatch (or sha512sum the
# https://github.com/ersh1/OpenAnimationReplacer/archive/<REF>.tar.gz download), and bump "version" in
# vcpkg.json to the OAR version named in that commit message.
vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO ersh1/OpenAnimationReplacer
    REF 4d8c0f1b0822e0c979256180e066f3a8f1c26786 # "Version 3.2.1"
    SHA512 18c5952d9586ab91dbb43ac3bd7700f9ffad52910c81518c1f94846946b8da0731ca5b8737a5872493df6eac4211c507d8669a3098b4037edcd93460546d5517
    HEAD_REF main
)

# Only the condition API is used. Headers and the matching .cpp files sit together so the .cpp files'
# relative #includes keep working.
set(OAR_API_FILES
    OpenAnimationReplacer-ConditionTypes.h
    OpenAnimationReplacer-ConditionTypes.cpp
    OpenAnimationReplacer-SharedTypes.h
    OpenAnimationReplacerAPI-Conditions.h
    OpenAnimationReplacerAPI-Conditions.cpp
)
list(TRANSFORM OAR_API_FILES PREPEND "${SOURCE_PATH}/src/API/" OUTPUT_VARIABLE OAR_API_PATHS)
file(INSTALL ${OAR_API_PATHS} DESTINATION "${CURRENT_PACKAGES_DIR}/include/oar-api")

# The modding exception in EXCEPTIONS is part of the license terms; ship it next to COPYING.
file(INSTALL "${SOURCE_PATH}/COPYING" "${SOURCE_PATH}/EXCEPTIONS" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
file(INSTALL "${CMAKE_CURRENT_LIST_DIR}/usage" DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}")
vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/COPYING" "${SOURCE_PATH}/EXCEPTIONS")

