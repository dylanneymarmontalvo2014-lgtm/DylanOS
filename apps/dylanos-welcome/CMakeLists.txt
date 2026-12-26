cmake_minimum_required(VERSION 3.16)

project(dylanos-welcome VERSION 1.0.0 LANGUAGES C CXX)

# DylanOS Welcome: React nativo (sin navegador) + núcleo de datos Rust.
#  - shell/  contenedor Qt: QJSEngine ejecuta React y SceneWidget pinta el árbol.
#  - core/   núcleo Rust sin dependencias (cargo build --offline, como Process).
#  - ui/     React + TypeScript; `npm run build` genera ui/dist/welcome.js.
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

include(GNUInstallDirs)

find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui Widgets Qml)

option(DYLANOS_WELCOME_SKIP_CORE "Enlaza una libcore.a ya construida (sin cargo)" OFF)
set(DYLANOS_WELCOME_BUNDLE "${CMAKE_CURRENT_SOURCE_DIR}/ui/dist/welcome.js" CACHE FILEPATH
    "Paquete JavaScript de la interfaz (npm run build en ui/)")

set(CORE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/core)
set(CORE_LIB ${CORE_DIR}/target/release/libdylanos_welcome_core.a)

if(NOT DYLANOS_WELCOME_SKIP_CORE)
    find_program(CARGO_EXECUTABLE cargo REQUIRED)
    add_custom_command(
        OUTPUT ${CORE_LIB}
        COMMAND ${CARGO_EXECUTABLE} build --release --offline --locked
                --manifest-path ${CORE_DIR}/Cargo.toml
        DEPENDS ${CORE_DIR}/src/lib.rs ${CORE_DIR}/src/desktop.rs ${CORE_DIR}/src/json.rs
                ${CORE_DIR}/src/packages.rs ${CORE_DIR}/src/shortcuts.rs
                ${CORE_DIR}/src/state.rs ${CORE_DIR}/src/system.rs
        COMMENT "Compilando el núcleo Rust de DylanOS Welcome"
        VERBATIM
    )
    add_custom_target(dylanos_welcome_core ALL DEPENDS ${CORE_LIB})
endif()

if(NOT EXISTS ${CORE_LIB})
    message(FATAL_ERROR "Falta ${CORE_LIB}. Compílalo con: cd ${CORE_DIR} && cargo build --release")
endif()

add_executable(dylanos-welcome
    shell/main.cpp
    shell/node.cpp
    shell/node.h
    shell/scenewidget.cpp
    shell/scenewidget.h
    shell/coreapi.h
)
if(NOT DYLANOS_WELCOME_SKIP_CORE)
    add_dependencies(dylanos-welcome dylanos_welcome_core)
endif()
target_link_libraries(dylanos-welcome PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets Qt6::Qml
    ${CORE_LIB} ${CMAKE_DL_LIBS} pthread m)

install(TARGETS dylanos-welcome RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES org.dylanos.welcome.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES assets/icons/org.dylanos.welcome.svg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
foreach(size 48 64 128 256)
    install(FILES assets/icons/org.dylanos.welcome-${size}.png
            DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/${size}x${size}/apps
            RENAME org.dylanos.welcome.png)
endforeach()
install(DIRECTORY assets/ DESTINATION ${CMAKE_INSTALL_DATADIR}/dylanos/welcome/assets
        PATTERN "org.dylanos.welcome*" EXCLUDE)
if(EXISTS ${DYLANOS_WELCOME_BUNDLE})
    install(FILES ${DYLANOS_WELCOME_BUNDLE} DESTINATION ${CMAKE_INSTALL_DATADIR}/dylanos/welcome)
else()
    message(WARNING "No existe ${DYLANOS_WELCOME_BUNDLE}: ejecuta `npm run build` en ui/ antes de instalar")
endif()
# Listas reales de paquetes que Welcome consulta (dpkg y apt-get -s).
set(DYLANOS_PACKAGES_SRC "${CMAKE_CURRENT_SOURCE_DIR}/../../packages" CACHE PATH
    "Directorio con packages/<perfil>/packages.list")
foreach(profile iot gaming development)
    install(FILES ${DYLANOS_PACKAGES_SRC}/${profile}/packages.list
            DESTINATION ${CMAKE_INSTALL_DATADIR}/dylanos/welcome/packages/${profile})
endforeach()

enable_testing()
add_test(NAME welcome-render-smoke
    COMMAND ${CMAKE_COMMAND} -E env QT_QPA_PLATFORM=offscreen
            DYLANOS_WELCOME_ASSETS=${CMAKE_CURRENT_SOURCE_DIR}/assets
            $<TARGET_FILE:dylanos-welcome> --bundle ${DYLANOS_WELCOME_BUNDLE}
            --screenshot ${CMAKE_CURRENT_BINARY_DIR}/smoke.png --delay 1200)
