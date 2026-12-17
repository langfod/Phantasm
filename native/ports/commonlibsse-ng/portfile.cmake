# Overlay port for CommonLibSSE-NG, pinned to MinLL/CommonLibVR v4.39.5. SeverActionsNSFW keeps a byte copy of
# this port (its Native/ports): change it here first, then copy it there.
#
# Why this fork: Skyrim 1.7.99 and 1.7.104 ship a FORMAT-5 address library, which alandtse/CommonLibSSE-NG reads
# only after its MIT -> GPL-3.0 relicence (last MIT tag v4.39.3; its modding exception does not cover plugin code).
# MinLL/CommonLibVR (branch ng) is the MIT continuation of v4.39.3: it classifies minor >= 6 as AE, reads format 5
# under its own shared-mapping name (CommonLibVR-Offsets-f5-, so it cannot collide with another library's table),
# and UsesAddressLibrary() sets kVersionIndependentEx_AddressLibraryV5, which clears the SKSE 2.3.0+ gate.
#
# Do NOT move openvr to 4.39.5's submodule (SDK 1.0.15): it renames the interface version strings (IVRSystem_017
# -> _019, IVRCompositor_021 -> _022, IVROverlay_016 -> _018) that runtime VR_GetGenericInterface lookups use, and
# a mismatch makes the VR presenter go dormant silently. openvr stays at ebdea152 (SDK 1.0.10).

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO MinLL/CommonLibVR
    REF 550cc4fb9114649dcf526d1f3d73d710c5d7003b
    SHA512 a053d852b682d597acc9e7684740ab95f212e79542265a3e379ff0132bb333592051ddaa2ffc81b1f85fdbda080afe360f5dc7a54d15d1aa7982a98865ce7243
    HEAD_REF ng
)

# --- VR support ---------------------------------------------------------
# GitHub tarballs omit submodules, so extern/openvr arrives empty. Fetch openvr ebdea152 (see the header) into the
# layout CommonLibVR's CMake hardcodes (extern/openvr/{headers,lib/win64/openvr_api.lib}).
vcpkg_from_github(
    OUT_SOURCE_PATH OPENVR_SOURCE_PATH
    REPO ValveSoftware/openvr
    REF ebdea152f8aac77e9a6db29682b81d762159df7e
    SHA512 4fb668d933ac5b73eb4e97eb29816176e500a4eaebe2480cd0411c95edfb713d58312036f15db50884a2ef5f4ca44859e108dec2b982af9163cefcfc02531f63
    HEAD_REF master
)
file(GLOB _openvr_items "${OPENVR_SOURCE_PATH}/*")
file(COPY ${_openvr_items} DESTINATION "${SOURCE_PATH}/extern/openvr")

# VR crash fix: CommonLibVR routes the non-const BSPointerHandle::GetSmartPointer to address-library id 12785,
# which has no VR mapping, so VR crashes on the first handle deref. VR is re-pointed to the const id 12204
# (LookupReferenceByHandle), which is mapped; SE/AE ids are untouched. A string replace rather than a .patch, so
# whitespace cannot break it; it fails loudly if the line changes on a future bump.
set(_bsph "${SOURCE_PATH}/include/RE/B/BSPointerHandle.h")
file(READ "${_bsph}" _bsph_txt)
string(FIND "${_bsph_txt}" "RELOCATION_ID(12785, 12922)" _bsph_found)
if(_bsph_found EQUAL -1)
    message(FATAL_ERROR "[SeverActions] VR BSPointerHandle fix: RELOCATION_ID(12785, 12922) not found — CommonLibVR changed; re-verify the VR id fix.")
endif()
string(REPLACE
    "RELOCATION_ID(12785, 12922)"
    "REL::RelocationID(12785, 12922, 12204)"
    _bsph_txt "${_bsph_txt}")
file(WRITE "${_bsph}" "${_bsph_txt}")
# --------------------------------------------------------------------------


vcpkg_configure_cmake(
    SOURCE_PATH "${SOURCE_PATH}"
    PREFER_NINJA
    OPTIONS -DBUILD_TESTS=off -DSKSE_SUPPORT_XBYAK=off
)

vcpkg_install_cmake()

# Fix up CMake config files - CommonLibVR installs as CommonLibSSE
# Rename to CommonLibSSE to match the port name for find_package()
vcpkg_cmake_config_fixup(PACKAGE_NAME CommonLibSSE CONFIG_PATH lib/cmake/CommonLibSSE)

file(INSTALL "${OPENVR_SOURCE_PATH}/headers/openvr.h" DESTINATION ${CURRENT_PACKAGES_DIR}/include)
file(INSTALL "${SOURCE_PATH}/cmake/CommonLibSSE.cmake" DESTINATION "${CURRENT_PACKAGES_DIR}/share/CommonLibSSE")

# Install openvr_api.lib so its path in the exported targets file is relocatable
file(INSTALL "${OPENVR_SOURCE_PATH}/lib/win64/openvr_api.lib" DESTINATION "${CURRENT_PACKAGES_DIR}/lib")

# Patch the absolute buildtrees path to openvr_api.lib that CMake bakes into the exported targets
set(_openvr_repl [[:${_IMPORT_PREFIX}/lib/openvr_api.lib]])
file(READ "${CURRENT_PACKAGES_DIR}/share/CommonLibSSE/CommonLibSSE-targets.cmake" _targets)
string(REGEX REPLACE
    ":[A-Za-z]:[^;\"<>]*/openvr_api\\.lib"
    "${_openvr_repl}"
    _targets "${_targets}")
file(WRITE "${CURRENT_PACKAGES_DIR}/share/CommonLibSSE/CommonLibSSE-targets.cmake" "${_targets}")

file(REMOVE_RECURSE
    "${CURRENT_PACKAGES_DIR}/debug/include"
    "${CURRENT_PACKAGES_DIR}/debug/share"
)

vcpkg_install_copyright(FILE_LIST "${SOURCE_PATH}/LICENSE")
