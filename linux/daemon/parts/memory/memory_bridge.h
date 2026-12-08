#ifndef FLUTTER_PLUGIN_DAEMON_MEMORY_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_MEMORY_BRIDGE_H_

#include <glib.h>

#include "daemon/bridge/memory.g.h"
#include "daemon/core/part.h"

extern const DaemonPart daemon_memory_part;

gboolean daemon_meminfo_kilobytes(const gchar* contents,
                                        const gchar* key,
                                        gint64* kilobytes);

gboolean daemon_memory_pressure_from_psi(
    const gchar* contents,
    DaemonMemoryMemoryPressureMessage* pressure);

DaemonMemoryMemoryMessage* daemon_memory_message_from_proc(
    const gchar* meminfo,
    const gchar* psi);

#endif
