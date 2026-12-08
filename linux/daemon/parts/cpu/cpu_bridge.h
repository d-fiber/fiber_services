#ifndef FLUTTER_PLUGIN_DAEMON_CPU_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_CPU_BRIDGE_H_

#include <glib.h>

#include "daemon/bridge/cpu.g.h"
#include "daemon/core/part.h"

typedef struct {
  guint64 busy;
  guint64 total;
} DaemonCpuTimes;

typedef struct {
  gboolean has_times;
  DaemonCpuTimes times;
  gint64 sampled_at;
  gboolean has_load;
  double load;
} DaemonCpuWindow;

extern const DaemonPart daemon_cpu_part;

DaemonCpuCpuArchitectureMessage daemon_cpu_architecture_from_machine(
    const gchar* machine);

gchar* daemon_cpu_model_from_cpuinfo(const gchar* contents);

gboolean daemon_cpu_times_from_stat(const gchar* contents,
                                          DaemonCpuTimes* times);

gboolean daemon_cpu_load_between(const DaemonCpuTimes* previous,
                                 const DaemonCpuTimes* current,
                                 double* load);

void daemon_cpu_window_advance(DaemonCpuWindow* window,
                               const DaemonCpuTimes* current,
                               gint64 now);

#endif
