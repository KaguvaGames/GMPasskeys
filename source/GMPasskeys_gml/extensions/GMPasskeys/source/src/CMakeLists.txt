set(SRC_DIR ${CMAKE_CURRENT_LIST_DIR})

# GameMaker iOS integration (optional)
set(EXT_GM_XCODEPROJ_OVERRIDE "" CACHE STRING "" FORCE)
set(EXT_GM_APP_TARGET_OVERRIDE "" CACHE STRING "" FORCE)

# Public headers of the iOS xcframework
set(EXT_PUBLIC_HEADERS_IOS
    "${CMAKE_SOURCE_DIR}/src/ios/${PROJECT_NAME}_ios.h;${CMAKE_SOURCE_DIR}/code_gen/ios/${PROJECT_NAME}Internal_ios.h"
    CACHE STRING "Semicolon-separated list of public headers to embed in the iOS xcframework")
set(EXT_PUBLIC_HEADERS_TVOS "" CACHE STRING "Semicolon-separated list of public headers to embed in the tvOS xcframework")

# Android is Java only (AndroidSource/Java/GMPasskeys.java), nothing is built for it here
if(APPLE AND CMAKE_OSX_SYSROOT MATCHES "iphone")
  set(TARGET_SRCS "${SRC_DIR}/ios/GMPasskeys_ios.mm" "${SRC_DIR}/native/passkeys_apple.mm" "${SRC_DIR}/native/passkeys_text.cpp")
else()
  file(GLOB TARGET_SRCS CONFIGURE_DEPENDS "${SRC_DIR}/native/*.cpp")
  if(APPLE)
    list(APPEND TARGET_SRCS "${SRC_DIR}/native/passkeys_apple.mm")
  endif()
endif()
if(APPLE)
  set_source_files_properties("${SRC_DIR}/native/passkeys_apple.mm" PROPERTIES COMPILE_FLAGS "-fobjc-arc")
endif()
target_sources(${PROJECT_NAME} PRIVATE ${TARGET_SRCS})
target_include_directories(${PROJECT_NAME} PRIVATE "${SRC_DIR}" "${SRC_DIR}/native")

# No path of the machine that built it inside the compiled files
if(MSVC)
  target_link_options(${PROJECT_NAME} PRIVATE "/PDBALTPATH:%_PDB%" /OPT:REF /OPT:ICF)
  target_compile_options(${PROJECT_NAME} PRIVATE /Gy /Gw /EHsc)
  target_link_libraries(${PROJECT_NAME} PRIVATE user32)
else()
  target_compile_options(${PROJECT_NAME} PRIVATE "-ffile-prefix-map=${CMAKE_SOURCE_DIR}=." -ffunction-sections -fdata-sections)
  if(APPLE)
    if(NOT CMAKE_OSX_SYSROOT MATCHES "iphone")
      target_link_options(${PROJECT_NAME} PRIVATE -Wl,-dead_strip -Wl,-x)
      target_link_libraries(${PROJECT_NAME} PRIVATE "-framework Foundation" "-framework AppKit" "-framework LocalAuthentication" "-weak_framework AuthenticationServices")
    endif()
  else()
    target_link_options(${PROJECT_NAME} PRIVATE -Wl,--gc-sections -s)
  endif()
endif()
