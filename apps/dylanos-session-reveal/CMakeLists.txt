cmake_minimum_required(VERSION 3.16)
project(dylanos-session-reveal VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

include(GNUInstallDirs)
include(CTest)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml DBus)
find_package(KF6IdleTime REQUIRED)

if(BUILD_TESTING)
    find_package(Qt6 6.4 REQUIRED COMPONENTS Test)
endif()

# Plugin QML org.dylanos.reveal para coordinar la entrada de widgets desde plasmashell.
add_library(dylanosrevealplugin MODULE
    src/RevealBridge.cpp
    src/RevealBridge.h
    src/RevealPlugin.cpp
    src/RevealPlugin.h
)

target_link_libraries(dylanosrevealplugin PRIVATE
    Qt6::Core
    Qt6::Qml
    Qt6::DBus
)

# Demonio ligero de sesión orientado a eventos (sin sondeo activo) para
# detectar encendido de pantalla, tapa de laptop, DPMS y desbloqueo.
add_executable(dylanos-reveal-daemon
    src/WakeMonitor.cpp
    src/WakeMonitor.h
    src/WallpaperResolver.cpp
    src/WallpaperResolver.h
    src/main.cpp
)

target_link_libraries(dylanos-reveal-daemon PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::DBus
    KF6::IdleTime
)

set(DYLANOS_REVEAL_QMLDIR "${CMAKE_INSTALL_LIBDIR}/qt6/qml/org/dylanos/reveal")

install(TARGETS dylanosrevealplugin
    LIBRARY DESTINATION "${DYLANOS_REVEAL_QMLDIR}"
)
install(FILES qml/qmldir
    DESTINATION "${DYLANOS_REVEAL_QMLDIR}"
)
install(TARGETS dylanos-reveal-daemon
    RUNTIME DESTINATION "${CMAKE_INSTALL_BINDIR}"
)

if(BUILD_TESTING)
    add_executable(tst_session_reveal
        tests/tst_session_reveal.cpp
        src/WallpaperResolver.cpp
        src/WallpaperResolver.h
        src/WakeMonitor.cpp
        src/WakeMonitor.h
    )
    target_include_directories(tst_session_reveal PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}/src")
    target_link_libraries(tst_session_reveal PRIVATE
        Qt6::Core
        Qt6::Gui
        Qt6::DBus
        Qt6::Test
        KF6::IdleTime
    )
    add_test(NAME tst_session_reveal COMMAND tst_session_reveal)
endif()
