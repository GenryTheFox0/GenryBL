cmake_minimum_required(VERSION 3.21)
project(GenryBL VERSION 2.2.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# On some localized Windows setups CMake decodes cl's UTF-8 /showIncludes
# marker using the console code page. Ninja then records zero dependencies
# and links stale objects when a shared struct changes. Probe the actual
# compiler only for the corrupted marker, never hardcode translated text.
if(MSVC AND CMAKE_GENERATOR MATCHES "^Ninja" AND CMAKE_CL_SHOWINCLUDES_PREFIX MATCHES "[╨╤]")
    set(_gb_probe "${CMAKE_CURRENT_BINARY_DIR}/CMakeFiles/gb_showincludes")
    file(WRITE "${_gb_probe}.h" "// include marker\n")
    file(WRITE "${_gb_probe}.cpp" "#include \"gb_showincludes.h\"\n")
    execute_process(COMMAND "${CMAKE_CXX_COMPILER}" /nologo /showIncludes /Zs "${_gb_probe}.cpp"
                    OUTPUT_VARIABLE _gb_out ERROR_VARIABLE _gb_out RESULT_VARIABLE _gb_rc ENCODING UTF-8)
    if(_gb_rc EQUAL 0 AND _gb_out MATCHES "([^\r\n]+:)[ \t]+[A-Za-z]:[^\r\n]*gb_showincludes\\.h")
        set(CMAKE_CL_SHOWINCLUDES_PREFIX "${CMAKE_MATCH_1}")
        set(CMAKE_CXX_CL_SHOWINCLUDES_PREFIX "${CMAKE_MATCH_1}")
    else()
        message(FATAL_ERROR "Cannot detect the MSVC include marker. Reconfigure in a UTF-8 console.")
    endif()
endif()

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2 Multimedia Concurrent Network ShaderTools)
qt_standard_project_setup(REQUIRES 6.8)

# GB_RELEASE=ON: the build for people (GitHub): the same program, only its own lists go to work/ and no edition badge;
# OFF = a developer build: its «Удалённые» / face fixes go straight into data/ (they ship with the program).
option(GB_RELEASE "Public release build" OFF)
if(GB_RELEASE)
    add_compile_definitions(GB_RELEASE=1)
endif()

if(MSVC)
    add_compile_options(/utf-8 /W3 /permissive- /Zc:__cplusplus)
    # a PDB for the release too: the crash catcher (src/app/CrashCatcher.cpp) turns addresses into GenryBL's own
    # function names and lines; /OPT:REF/ICF keep the exe as lean as without it
    add_compile_options($<$<CONFIG:Release>:/Zi>)
    add_link_options($<$<CONFIG:Release>:/DEBUG> $<$<CONFIG:Release>:/OPT:REF> $<$<CONFIG:Release>:/OPT:ICF>)
endif()

# ---- core: compiler, ES assets, preview, builder (no UI) ----
add_library(gb_core STATIC
    src/core/Text.cpp
    src/core/AudioPath.cpp
    src/core/RpyImport.cpp
    src/core/Py.cpp
    src/core/Pickle.cpp
    src/core/Rpa.cpp
    src/core/Compiler.cpp
    src/core/EsAssets.cpp
    src/core/Scene.cpp
    src/core/Renderer.cpp
    src/core/Builder.cpp
    src/core/Lint.cpp
    src/core/Forms.cpp
    src/core/Weather.cpp
    src/core/Library.cpp
    src/core/PhoneAssets.cpp
    src/core/Screenplay.cpp
    src/core/Overlays.cpp
    src/core/Wardrobe.cpp
    src/core/Cinema.cpp
    src/core/History.cpp
    src/core/Graph.cpp
    src/core/Timeline.cpp
    src/core/Fuzz.cpp
    src/core/Crash.cpp
    src/core/Discord.cpp
    src/core/ModHub.cpp
)
target_include_directories(gb_core PUBLIC src/core)
target_link_libraries(gb_core PUBLIC Qt6::Core Qt6::Gui Qt6::Concurrent Qt6::Network PRIVATE Qt6::CorePrivate)

qt_add_executable(gb_selftest tools/selftest.cpp)
set_target_properties(gb_selftest PROPERTIES WIN32_EXECUTABLE OFF)
target_link_libraries(gb_selftest PRIVATE gb_core)
target_compile_definitions(gb_selftest PRIVATE GB_SOURCE_DIR="${CMAKE_SOURCE_DIR}")

qt_add_executable(gb_escu_test EXCLUDE_FROM_ALL tools/escu_selftest.cpp src/app/EscuClient.cpp src/app/EscuClient.h)
set_target_properties(gb_escu_test PROPERTIES WIN32_EXECUTABLE OFF)
target_include_directories(gb_escu_test PRIVATE src/app)
target_link_libraries(gb_escu_test PRIVATE Qt6::Core)

qt_add_executable(gb_cli tools/gb_cli.cpp)
set_target_properties(gb_cli PROPERTIES WIN32_EXECUTABLE OFF)
target_link_libraries(gb_cli PRIVATE gb_core)
target_compile_definitions(gb_cli PRIVATE GB_SOURCE_DIR="${CMAKE_SOURCE_DIR}")

# ---- the app: C++ engine + QML UI ----
qt_add_executable(GenryBL WIN32 src/app/main.cpp src/app.rc)
set_source_files_properties(qml/Theme.qml qml/Sfx.qml qml/Music.qml qml/Ambience.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
qt_add_qml_module(GenryBL
    URI GenryBL
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/Theme.qml
        qml/Sfx.qml
        qml/Music.qml
        qml/Ambience.qml
        qml/LiveBoard.qml
        qml/BoardText.qml
        qml/LanguagePicker.qml
        qml/InkText.qml
        qml/PillButton.qml
        qml/DarkTab.qml
        qml/DarkCombo.qml
        qml/SmoothImage.qml
        qml/Toasts.qml
        qml/MainMenuScreen.qml
        qml/AlbumScreen.qml
        qml/SettingsScreen.qml
        qml/GalleryScreen.qml
        qml/Launcher.qml
        qml/DialogueDialog.qml
        qml/ImagePicker.qml
        qml/ItemPicker.qml
        qml/FieldInput.qml
        qml/CommandForm.qml
        qml/MapEditor.qml
        qml/ScreenplayDialog.qml
        qml/LibraryBrowser.qml
        qml/ChoiceDialog.qml
        qml/ModTitleDialog.qml
        qml/ExportDialog.qml
        qml/EscuPanel.qml
        qml/EscuDemo.qml
        qml/HistoryDialog.qml
        qml/StoryMap.qml
        qml/ModFilesDialog.qml
        qml/LabDialog.qml
        qml/SearchAllDialog.qml
        qml/BreakDialog.qml
        qml/CrashDialog.qml
        qml/BootScreen.qml
        qml/CenterScreen.qml
        qml/Timeline.qml
        qml/Editor.qml
        qml/CodeEditor.qml
        qml/Palette.qml
        qml/CharacterBrowser.qml
        qml/BackgroundBrowser.qml
        qml/AudioBrowser.qml
        qml/PreviewPane.qml
        qml/HeroInspector.qml
        qml/CinemaView.qml
        qml/FaceFixDialog.qml
        qml/SummerBackdrop.qml
        qml/AgeGate.qml
        qml/SetupScreen.qml
        qml/InstallerView.qml
        qml/DarkCheck.qml
    SOURCES
        src/app/Engine.h src/app/Engine.cpp
        src/app/EscuClient.h src/app/EscuClient.cpp
        src/app/I18n.h src/app/I18n.cpp
        src/app/Images.h src/app/Images.cpp
        src/app/Highlighter.h src/app/Highlighter.cpp
        src/app/Installer.cpp
        src/app/Updater.cpp
        src/app/Hub.cpp
        src/app/CrashCatcher.h src/app/CrashCatcher.cpp
)
# the living menu: wind in the leaves of the camp picture (qml/LiveBoard.qml) -> qrc:/shaders/menuwind.frag.qsb
qt_add_shaders(GenryBL "genrybl_shaders"
    PREFIX "/shaders"
    BASE qml/shaders
    FILES qml/shaders/menuwind.frag qml/shaders/boardgold.frag
)
target_include_directories(GenryBL PRIVATE src/app)
target_link_libraries(GenryBL PRIVATE gb_core Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::Multimedia Qt6::Concurrent Qt6::Network)
if(WIN32)
    target_link_libraries(GenryBL PRIVATE ole32 shell32 uuid dbghelp dwmapi)
endif()

# ---- GenryBL_Setup.exe: the one-file installer (plain Win32, the zipped program is appended by make_release.py)
if(WIN32)
    add_executable(GenryBL_Setup WIN32 tools/setup_boot.cpp src/app.rc)
    target_link_libraries(GenryBL_Setup PRIVATE comctl32 shell32)
    # the static C runtime: the one file people download starts on a clean Windows (no VC++ Redistributable)
    set_property(TARGET GenryBL_Setup PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded")
endif()

# ---- gb_workshop.exe: «Выложить в Мастерскую Steam» - a child process with the game's own steam_api64.dll (plain Win32)
if(WIN32)
    add_executable(gb_workshop tools/gb_workshop.cpp)
    set_property(TARGET gb_workshop PROPERTY MSVC_RUNTIME_LIBRARY "MultiThreaded")
endif()
