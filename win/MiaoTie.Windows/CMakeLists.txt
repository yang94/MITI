cmake_minimum_required(VERSION 3.22)
project(MiaoTie VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
set(CMAKE_AUTOUIC ON)

# ---- Detect target platform (supports cross-compilation from macOS/Linux) ----
# CROSS_COMPILING is set by our toolchain; WIN32 is auto-detected by CMake
# for cross-compilation, we manually set WIN32 via toolchain add_definitions
if(NOT WIN32 AND NOT CROSS_COMPILING AND NOT APPLE AND NOT UNIX)
    # Native Linux/MinGW build with WIN32 target
    set(WIN32 TRUE)
endif()

if(DEFINED CROSS_COMPILING AND CROSS_COMPILING)
    set(WIN32 TRUE)
    message(STATUS "Cross-compiling for Windows (MinGW)")
endif()

# ---- Qt 6 ----
find_package(Qt6 REQUIRED COMPONENTS
    Core
    Gui
    Widgets
    Network
    Svg
    Qml
)

# ---- Sources ----
set(SOURCES
    src/main.cpp

    # App
    src/app/Application.cpp

    # Models
    src/models/ClipboardItem.cpp
    src/models/ClipboardContentType.cpp
    src/models/ContactInfo.cpp

    # Services
    src/services/ClipboardManager.cpp
    src/services/SearchService.cpp
    src/services/GlobalHotkey.cpp

    # UI - Main
    src/ui/ClipboardPanel.cpp
    src/ui/CopyPillWidget.cpp
    src/ui/QuickActionsPanel.cpp
    src/ui/SettingsPanel.cpp

    # UI - Cards
    src/ui/cards/ClipboardCard.cpp
    src/ui/cards/ClipboardListView.cpp

    # UI - Preview
    src/ui/preview/ImagePreview.cpp
    src/ui/preview/CodePreview.cpp
    src/ui/preview/MarkdownPreview.cpp
    src/ui/preview/WebPreview.cpp
    src/ui/preview/AddressMapPreview.cpp

    # UI - Tools
    src/ui/tools/CalculatorTool.cpp
    src/ui/tools/ColorPickerTool.cpp
    src/ui/tools/QRTool.cpp
    src/ui/tools/NotesTool.cpp
    src/ui/tools/TranslatorTool.cpp

    # Settings
    src/settings/SettingsManager.cpp

    # Design
    src/design/DesignTokens.cpp
)

set(HEADERS
    src/app/Application.h
    src/models/ClipboardItem.h
    src/models/ClipboardContentType.h
    src/models/ContactInfo.h
    src/models/FilterGroup.h
    src/services/ClipboardManager.h
    src/services/SearchService.h
    src/services/GlobalHotkey.h
    src/ui/ClipboardPanel.h
    src/ui/CopyPillWidget.h
    src/ui/QuickActionsPanel.h
    src/ui/SettingsPanel.h
    src/ui/cards/ClipboardCard.h
    src/ui/cards/ClipboardListView.h
    src/ui/preview/ImagePreview.h
    src/ui/preview/CodePreview.h
    src/ui/preview/MarkdownPreview.h
    src/ui/preview/WebPreview.h
    src/ui/preview/AddressMapPreview.h
    src/ui/tools/CalculatorTool.h
    src/ui/tools/ColorPickerTool.h
    src/ui/tools/QRTool.h
    src/ui/tools/NotesTool.h
    src/ui/tools/TranslatorTool.h
    src/settings/SettingsManager.h
    src/design/DesignTokens.h
)

# ---- Resources (icon, version info, manifest) ----
set(RESOURCE_FILES)
if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/resources/app.ico)
    list(APPEND RESOURCE_FILES resources/app.ico)
endif()
if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/resources/app.rc)
    # For MinGW: use a generated .rc that includes the manifest
    if(WIN32 AND NOT MSVC)
        # MinGW/windres can embed manifest directly in .rc
        # We'll copy the original .rc and prepend manifest resource
        set(MINGW_RC ${CMAKE_CURRENT_BINARY_DIR}/resources/app_mingw.rc)
        file(WRITE ${MINGW_RC} "/* Auto-generated for MinGW - includes manifest */\n")
        file(APPEND ${MINGW_RC} "#include <windows.h>\n")
        if(EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/resources/app.manifest)
            file(APPEND ${MINGW_RC} "1 24 \"${CMAKE_CURRENT_SOURCE_DIR}/resources/app.manifest\"\n")
        endif()
        file(APPEND ${MINGW_RC} "IDI_ICON1  ICON  \"${CMAKE_CURRENT_SOURCE_DIR}/resources/app.ico\"\n")
        list(APPEND RESOURCE_FILES ${MINGW_RC})
    else()
        list(APPEND RESOURCE_FILES resources/app.rc)
    endif()
endif()

# ---- Executable ----
if(WIN32)
    add_executable(${PROJECT_NAME} WIN32 ${SOURCES} ${HEADERS} ${RESOURCE_FILES})
    target_link_libraries(${PROJECT_NAME} PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Widgets
        Qt6::Network
        Qt6::Svg
        Qt6::Qml
        dwmapi
        user32
        gdi32
        shell32
    )
    set_target_properties(${PROJECT_NAME} PROPERTIES
        WIN32_EXECUTABLE TRUE
    )
    # Set RC include dir so app.rc can find windows.h
    # For MinGW cross-compilation, we need the MinGW system include path
    if(MSVC)
        target_include_directories(${PROJECT_NAME} PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/resources)
    else()
        # MinGW - windres inherits the target include dirs automatically
        target_include_directories(${PROJECT_NAME} PRIVATE
            ${CMAKE_CURRENT_SOURCE_DIR}/resources
            ${CMAKE_CURRENT_SOURCE_DIR}/src
        )
    endif()
else()
    add_executable(${PROJECT_NAME} ${SOURCES} ${HEADERS})
    find_package(OpenGL REQUIRED)
    target_link_libraries(${PROJECT_NAME} PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::Widgets
        Qt6::Network
        Qt6::Svg
        Qt6::Qml
        OpenGL::GL
    )
endif()

target_include_directories(${PROJECT_NAME} PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/src)

# Copy resources to binary dir
file(COPY ${CMAKE_CURRENT_SOURCE_DIR}/resources/ DESTINATION ${CMAKE_CURRENT_BINARY_DIR}/resources)

# Windows manifest embedding
if(WIN32)
    if(MSVC AND EXISTS ${CMAKE_CURRENT_SOURCE_DIR}/resources/app.manifest)
        # MSVC: mt.exe embeds manifest during build when .manifest file is next to .exe
        configure_file(
            ${CMAKE_CURRENT_SOURCE_DIR}/resources/app.manifest
            ${CMAKE_CURRENT_BINARY_DIR}/${PROJECT_NAME}.exe.manifest
            COPYONLY
        )
    endif()
    # MinGW: manifest is embedded via windres in the generated .rc file above
endif()
