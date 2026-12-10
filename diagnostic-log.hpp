#pragma once

// Writes plugin diagnostics both to OBS's normal log and to a dedicated
// per-run file under the user's Downloads directory.
void multi_output_log(int log_level, const char *format, ...);
