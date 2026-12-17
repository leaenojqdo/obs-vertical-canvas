# Apply the UI-label extension to the pinned obs-pipewire-audio-capture submodule.
# Keep the stream-selection key (node-id:<id>) unchanged; only its human label changes.
set(PW_SOURCE "${CMAKE_CURRENT_SOURCE_DIR}/third_party/obs-pipewire-audio-capture/src/pipewire-audio-capture-app.c")
if(NOT EXISTS "${PW_SOURCE}")
  message(FATAL_ERROR "PipeWire capture source is missing: ${PW_SOURCE}")
endif()
file(READ "${PW_SOURCE}" PW_CONTENT)

set(OLD_STRUCT [=[	const char *name;
	const char *app_name;
	const char *binary;]=])
set(NEW_STRUCT [=[	const char *name;
	const char *app_name;
	const char *description;
	const char *media_name;
	const char *media_title;
	const char *binary;]=])
set(OLD_FREE [=[	bfree((void *)node->name);
}]=])
set(NEW_FREE [=[	bfree((void *)node->name);
	bfree((void *)node->description);
	bfree((void *)node->media_name);
	bfree((void *)node->media_title);
}]=])
set(OLD_SIGNATURE [=[static void register_target_node(struct obs_pw_audio_capture_app *pwac, uint32_t global_id, uint32_t client_id,
				 const char *app_name, const char *name)]=])
set(NEW_SIGNATURE [=[static void register_target_node(struct obs_pw_audio_capture_app *pwac, uint32_t global_id, uint32_t client_id,
				 const char *app_name, const char *name, const char *description,
				 const char *media_name, const char *media_title)]=])
set(OLD_ASSIGN [=[	node->name = bstrdup(name);
	node->app_name = bstrdup(app_name);
	node->binary = NULL;]=])
set(NEW_ASSIGN [=[	node->name = bstrdup(name);
	node->app_name = bstrdup(app_name);
	node->description = bstrdup(description);
	node->media_name = bstrdup(media_name);
	node->media_title = bstrdup(media_title);
	node->binary = NULL;]=])
set(OLD_CALL [=[			register_target_node(pwac, id, client_id, node_app_name, node_name);]=])
set(NEW_CALL [=[			const char *node_description = spa_dict_lookup(props, PW_KEY_NODE_DESCRIPTION);
			const char *media_name = spa_dict_lookup(props, "media.name");
			const char *media_title = spa_dict_lookup(props, "media.title");
			register_target_node(pwac, id, client_id, node_app_name, node_name, node_description, media_name,
					     media_title);]=])
set(OLD_LIST [=[		struct dstr stream_label;
		struct dstr stream_value;
		dstr_init(&stream_label);
		dstr_init(&stream_value);
		dstr_printf(&stream_label, "%s — %s [PipeWire %u]", display,
			    node->name ? node->name : "Audio stream", node->id);
		dstr_printf(&stream_value, "node-id:%u", node->id);]=])
set(NEW_LIST [=[		const char *stream_title = node->media_title;
		if (!stream_title || !*stream_title)
			stream_title = node->media_name;
		if (!stream_title || !*stream_title)
			stream_title = node->description;
		if (!stream_title || !*stream_title)
			stream_title = node->name ? node->name : "Audio stream";
		struct dstr stream_label;
		struct dstr stream_value;
		dstr_init(&stream_label);
		dstr_init(&stream_value);
		dstr_printf(&stream_label, "%s — %s [PipeWire node %u]",
			    node->app_name ? node->app_name : display, stream_title, node->id);
		dstr_printf(&stream_value, "node-id:%u", node->id);]=])

foreach(required OLD_STRUCT OLD_FREE OLD_SIGNATURE OLD_ASSIGN OLD_CALL OLD_LIST)
  string(FIND "${PW_CONTENT}" "${${required}}" offset)
  if(offset EQUAL -1)
    message(FATAL_ERROR "Pinned PipeWire source mismatch at ${required}; refusing metadata-label patch")
  endif()
endforeach()

string(REPLACE "${OLD_STRUCT}" "${NEW_STRUCT}" PW_CONTENT "${PW_CONTENT}")
string(REPLACE "${OLD_FREE}" "${NEW_FREE}" PW_CONTENT "${PW_CONTENT}")
string(REPLACE "${OLD_SIGNATURE}" "${NEW_SIGNATURE}" PW_CONTENT "${PW_CONTENT}")
string(REPLACE "${OLD_ASSIGN}" "${NEW_ASSIGN}" PW_CONTENT "${PW_CONTENT}")
string(REPLACE "${OLD_CALL}" "${NEW_CALL}" PW_CONTENT "${PW_CONTENT}")
string(REPLACE "${OLD_LIST}" "${NEW_LIST}" PW_CONTENT "${PW_CONTENT}")
file(WRITE "${PW_SOURCE}" "${PW_CONTENT}")
