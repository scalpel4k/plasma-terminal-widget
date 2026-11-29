# SPDX-License-Identifier: GPL-2.0-or-later
#
# The shell module: the parts of a popup widget that do not care what the tabs
# hold (the tab strip, and reading text files). It depends on no renderer, so more widgets can
# import it next to their own module. See doc/adr/0001-shell-module.md.

set(PT_SHELL_OUTPUT_DIR ${CMAKE_BINARY_DIR}/qml/${PT_SHELL_URI_PATH})

qt_add_qml_module(plasmaterminalshellplugin
    URI ${PT_SHELL_URI}
    VERSION 1.0
    PLUGIN_TARGET plasmaterminalshellplugin
    OUTPUT_DIRECTORY ${PT_SHELL_OUTPUT_DIR}
    NO_PLUGIN_OPTIONAL
    # Uses Plasma and Kirigami, which are only there at run time.
    NO_CACHEGEN
    NO_LINT
    QML_FILES
        qml/TabStrip.qml
    SOURCES
        textfile.h
        textfile.cpp
)

target_link_libraries(plasmaterminalshellplugin PRIVATE Qt6::Core Qt6::Qml Qt6::Quick)
