# --- Detect if the plugin is build out of tree or not ---
if(CMAKE_PROJECT_NAME STREQUAL "obs-studio")
  set(BUILD_OUT_OF_TREE OFF)
else()
  set(BUILD_OUT_OF_TREE ON)
  cmake_minimum_required(VERSION 3.16...3.26)
endif()
include("${CMAKE_CURRENT_SOURCE_DIR}/cmake/common/bootstrap.cmake" NO_POLICY_SCOPE)

project(${_name} VERSION ${_version})

include(compilerconfig)
include(defaults)
include(helpers)

add_library(${PROJECT_NAME} MODULE)

target_link_libraries(${PROJECT_NAME} PRIVATE OBS::libobs)

if(BUILD_OUT_OF_TREE)
  find_package(libobs REQUIRED)
  find_package(obs-frontend-api REQUIRED)
  target_link_libraries(${PROJECT_NAME} PRIVATE OBS::obs-frontend-api)
else()
  target_link_libraries(${PROJECT_NAME} PRIVATE OBS::frontend-api)
endif()

find_package(Qt6 COMPONENTS Widgets Core)
if(BUILD_OUT_OF_TREE)
  if(OS_LINUX OR OS_FREEBSD OR OS_OPENBSD)
    find_package(Qt6 REQUIRED Gui)
  endif()
endif()
target_link_libraries(${PROJECT_NAME} PRIVATE Qt::Core Qt::Widgets)

if((OS_LINUX OR OS_FREEBSD OR OS_OPENBSD) AND Qt6_VERSION VERSION_LESS "6.9.0")
  find_package(Qt6 COMPONENTS GuiPrivate)
  target_link_libraries(${PROJECT_NAME} PRIVATE Qt::GuiPrivate)
endif()

target_compile_options(
${PROJECT_NAME} PRIVATE $<$<C_COMPILER_ID:Clang,AppleClang>:-Wno-quoted-include-in-framework-header
                                -Wno-comma>)
set_target_properties(${PROJECT_NAME} PROPERTIES MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>DLL")
set_target_properties(
${PROJECT_NAME}
PROPERTIES AUTOMOC ON
            AUTOUIC ON
            AUTORCC ON)

if(BUILD_OUT_OF_TREE)
  find_package(CURL REQUIRED)
endif()
target_link_libraries(${PROJECT_NAME} PRIVATE CURL::libcurl)

configure_file(${CMAKE_CURRENT_SOURCE_DIR}/version.h.in ${CMAKE_CURRENT_SOURCE_DIR}/version.h)

if(OS_WINDOWS)
  configure_file(cmake/windows/resources/installer-Windows.iss.in "${CMAKE_CURRENT_BINARY_DIR}/installer-Windows.generated.iss")
endif()

target_sources(${PROJECT_NAME} PRIVATE
	diagnostic-log.cpp
	vertical-canvas.cpp
	scenes-dock.cpp
	sources-dock.cpp
	source-tree.cpp
	transitions-dock.cpp
	qt-display.cpp
	projector.cpp
	config-dialog.cpp
	hotkey-edit.cpp
	name-dialog.cpp
	audio-wrapper-source.c
	file-updater.c
	multi-canvas-source.c
	resources.qrc
	diagnostic-log.hpp
	vertical-canvas.hpp
	scenes-dock.hpp
	sources-dock.hpp
	source-tree.hpp
	transitions-dock.hpp
	qt-display.hpp
	projector.hpp
	display-helpers.hpp
	config-dialog.hpp
	hotkey-edit.hpp
	name-dialog.hpp
	audio-wrapper-source.h
	obs-websocket-api.h
	file-updater.h
	multi-canvas-source.h)

if(BUILD_OUT_OF_TREE)
	set_target_properties_plugin(${CMAKE_PROJECT_NAME} PROPERTIES OUTPUT_NAME ${_name})
else()
	set_target_properties_obs(${PROJECT_NAME} PROPERTIES FOLDER "plugins/aitum" PREFIX "")
endif()

# Linux has no built-in OBS per-application audio capture source. Bundle the
# PipeWire capture module so each production can own a private app-audio source.
if(OS_LINUX AND BUILD_OUT_OF_TREE)
	set(PIPEWIRE_CAPTURE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/third_party/obs-pipewire-audio-capture")
	set(PIPEWIRE_CAPTURE_SOURCE "${PIPEWIRE_CAPTURE_DIR}/src/pipewire-audio-capture-app.c")
	if(EXISTS "${PIPEWIRE_CAPTURE_SOURCE}")
		file(READ "${PIPEWIRE_CAPTURE_SOURCE}" PIPEWIRE_CAPTURE_CONTENT)
		if(NOT PIPEWIRE_CAPTURE_CONTENT MATCHES "node-id:")
			# Exact substitutions are validated against the pinned upstream source.
			set(PIPEWIRE_OLD_TARGET [=[static bool node_is_targeted(struct obs_pw_audio_capture_app *pwac, struct target_node *node)
{
	bool targeted = false;
	for (size_t i = 0; i < pwac->selections.num && !targeted; i++) {
		const char *selection = pwac->selections.array[i];

		targeted = (astrcmpi(selection, node->binary) == 0 || astrcmpi(selection, node->app_name) == 0 ||
			    astrcmpi(selection, node->name) == 0);

		if (!targeted && node->client_id) {
			struct obs_pw_audio_proxy_list_iter iter;
			obs_pw_audio_proxy_list_iter_init(&iter, &pwac->clients);

			struct target_client *client;
			while (obs_pw_audio_proxy_list_iter_next(&iter, (void **)&client)) {
				if (client->id == node->client_id) {
					targeted = (astrcmpi(selection, client->binary) == 0 ||
						    astrcmpi(selection, client->app_name) == 0);
					break;
				}
			}
		}
	}

	return targeted ^ pwac->except;
}]=])
			set(PIPEWIRE_NEW_TARGET [=[static bool node_is_targeted(struct obs_pw_audio_capture_app *pwac, struct target_node *node)
{
	bool targeted = false;
	for (size_t i = 0; i < pwac->selections.num && !targeted; i++) {
		const char *selection = pwac->selections.array[i];

		/* node-id selections target one PipeWire playback stream. */
		if (strncmp(selection, "node-id:", 8) == 0) {
			char *end = NULL;
			unsigned long selected_id = strtoul(selection + 8, &end, 10);
			targeted = end != selection + 8 && *end == '\0' && selected_id == node->id;
		} else {
			targeted = (astrcmpi(selection, node->binary) == 0 ||
				    astrcmpi(selection, node->app_name) == 0 ||
				    astrcmpi(selection, node->name) == 0);

			if (!targeted && node->client_id) {
				struct obs_pw_audio_proxy_list_iter iter;
				obs_pw_audio_proxy_list_iter_init(&iter, &pwac->clients);

				struct target_client *client;
				while (obs_pw_audio_proxy_list_iter_next(&iter, (void **)&client)) {
					if (client->id == node->client_id) {
						targeted = (astrcmpi(selection, client->binary) == 0 ||
							    astrcmpi(selection, client->app_name) == 0);
						break;
					}
				}
			}
		}
	}

	return targeted ^ pwac->except;
}]=])
			set(PIPEWIRE_OLD_LIST [=[		if (!display) {
			display = node->name;
		}

		da_push_back(targets, &display);]=])
			set(PIPEWIRE_NEW_LIST [=[		if (!display) {
			display = node->name;
		}

		/* Add this PipeWire stream as a distinct selectable target.
		 * The node ID is runtime-scoped and may change after stream restart. */
		struct dstr stream_label;
		struct dstr stream_value;
		dstr_init(&stream_label);
		dstr_init(&stream_value);
		dstr_printf(&stream_label, "%s — %s [PipeWire %u]", display,
			    node->name ? node->name : "Audio stream", node->id);
		dstr_printf(&stream_value, "node-id:%u", node->id);
		obs_property_list_add_string(list, stream_label.array, stream_value.array);
		dstr_free(&stream_label);
		dstr_free(&stream_value);

		da_push_back(targets, &display);]=])
			string(FIND "${PIPEWIRE_CAPTURE_CONTENT}" "${PIPEWIRE_OLD_TARGET}" PIPEWIRE_TARGET_OFFSET)
			string(FIND "${PIPEWIRE_CAPTURE_CONTENT}" "${PIPEWIRE_OLD_LIST}" PIPEWIRE_LIST_OFFSET)
			if(PIPEWIRE_TARGET_OFFSET EQUAL -1 OR PIPEWIRE_LIST_OFFSET EQUAL -1)
				message(FATAL_ERROR "Pinned PipeWire source changed; refusing an unverified per-stream patch")
			endif()
			string(REPLACE "${PIPEWIRE_OLD_TARGET}" "${PIPEWIRE_NEW_TARGET}" PIPEWIRE_CAPTURE_CONTENT "${PIPEWIRE_CAPTURE_CONTENT}")
			string(REPLACE "${PIPEWIRE_OLD_LIST}" "${PIPEWIRE_NEW_LIST}" PIPEWIRE_CAPTURE_CONTENT "${PIPEWIRE_CAPTURE_CONTENT}")
			file(WRITE "${PIPEWIRE_CAPTURE_SOURCE}" "${PIPEWIRE_CAPTURE_CONTENT}")
		endif()
	endif()

	set(LEGACY ON CACHE BOOL "Build PipeWire audio capture for OBS versions below 33" FORCE)
	add_subdirectory(third_party/obs-pipewire-audio-capture)
endif()
		endif()
	endif()

	set(LEGACY ON CACHE BOOL "Build PipeWire audio capture for OBS versions below 33" FORCE)
	add_subdirectory(third_party/obs-pipewire-audio-capture)
endif()
