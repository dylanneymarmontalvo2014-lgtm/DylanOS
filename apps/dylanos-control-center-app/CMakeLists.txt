cmake_minimum_required(VERSION 3.16)

project(dylanos-control-center VERSION 1.0.0 LANGUAGES C CXX)

# Centro de Control de DylanOS: React nativo (sin navegador) + núcleo Rust.
#  - shell/  contenedor Qt de la emergente; el renderizador (SceneWidget) es el
#            de DylanOS Welcome y se compila desde DYLANOS_RENDERER_DIR.
#  - core/   núcleo Rust sin dependencias (cargo build --offline).
#  - ui/     React + TypeScript; `npm run build` genera ui/dist/control-center.js.
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

include(GNUInstallDirs)

find_package(Qt6 6.7 REQUIRED COMPONENTS Core Gui Widgets Qml Network)
# Opcionales: anclaje como capa en Wayland y blur de KWin.
find_package(LayerShellQt QUIET)
find_package(KF6WindowSystem QUIET)

set(DYLANOS_RENDERER_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../dylanos-welcome/shell" CACHE PATH
    "Fuentes del renderizador React nativo (SceneWidget) de DylanOS Welcome")
set(DYLANOS_CONTROL_CENTER_BUNDLE "${CMAKE_CURRENT_SOURCE_DIR}/ui/dist/control-center.js" CACHE FILEPATH
    "Paquete JavaScript de la interfaz (npm run build en ui/)")

set(CORE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/core)
set(CORE_LIB ${CORE_DIR}/target/release/libdylanos_control_center_core.a)
file(GLOB CORE_SOURCES ${CORE_DIR}/src/*.rs)

find_program(CARGO_EXECUTABLE cargo REQUIRED)
add_custom_command(
    OUTPUT ${CORE_LIB}
    COMMAND ${CARGO_EXECUTABLE} build --release --offline --locked
            --manifest-path ${CORE_DIR}/Cargo.toml
    DEPENDS ${CORE_SOURCES} ${CORE_DIR}/Cargo.toml
    COMMENT "Compilando el núcleo Rust del Centro de Control"
    VERBATIM
)
add_custom_target(dylanos_control_center_core ALL DEPENDS ${CORE_LIB})
add_library(dylanos_control_center_core_lib STATIC IMPORTED)
set_target_properties(dylanos_control_center_core_lib PROPERTIES IMPORTED_LOCATION ${CORE_LIB})
add_dependencies(dylanos_control_center_core_lib dylanos_control_center_core)

add_executable(dylanos-control-center
    shell/main.cpp
    shell/coreapi.h
    ${DYLANOS_RENDERER_DIR}/node.cpp
    ${DYLANOS_RENDERER_DIR}/node.h
    ${DYLANOS_RENDERER_DIR}/scenewidget.cpp
    ${DYLANOS_RENDERER_DIR}/scenewidget.h
)
target_include_directories(dylanos-control-center PRIVATE ${DYLANOS_RENDERER_DIR} shell)
target_link_libraries(dylanos-control-center PRIVATE Qt6::Core Qt6::Gui Qt6::Widgets Qt6::Qml Qt6::Network
    dylanos_control_center_core_lib ${CMAKE_DL_LIBS} pthread m)
if(LayerShellQt_FOUND)
    target_link_libraries(dylanos-control-center PRIVATE LayerShellQt::Interface)
    target_compile_definitions(dylanos-control-center PRIVATE DYLANOS_HAVE_LAYERSHELL)
else()
    message(STATUS "LayerShellQt no encontrado: en Wayland KWin colocará la emergente")
endif()
if(KF6WindowSystem_FOUND)
    target_link_libraries(dylanos-control-center PRIVATE KF6::WindowSystem)
    target_compile_definitions(dylanos-control-center PRIVATE DYLANOS_HAVE_KWINDOWSYSTEM)
else()
    message(STATUS "KF6WindowSystem no encontrado: la emergente no pedirá blur a KWin")
endif()

install(TARGETS dylanos-control-center RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES org.dylanos.controlcenter.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES assets/icons/org.dylanos.controlcenter.svg
        DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
if(EXISTS ${DYLANOS_CONTROL_CENTER_BUNDLE})
    install(FILES ${DYLANOS_CONTROL_CENTER_BUNDLE} DESTINATION ${CMAKE_INSTALL_DATADIR}/dylanos/control-center)
else()
    message(WARNING "No existe ${DYLANOS_CONTROL_CENTER_BUNDLE}: ejecuta `npm run build` en ui/ antes de instalar")
endif()

enable_testing()
add_test(NAME control-center-render-smoke
    COMMAND ${CMAKE_COMMAND} -E env QT_QPA_PLATFORM=offscreen
            $<TARGET_FILE:dylanos-control-center> --bundle ${DYLANOS_CONTROL_CENTER_BUNDLE}
            --screenshot ${CMAKE_CURRENT_BINARY_DIR}/smoke.png --delay 1500)
