#ifndef FLUTTER_PLUGIN_DAEMON_PART_H_
#define FLUTTER_PLUGIN_DAEMON_PART_H_

#include <flutter_linux/flutter_linux.h>

typedef struct {
  GObject* (*attach)(FlPluginRegistrar* registrar);
  void (*detach)(GObject* bridge, FlBinaryMessenger* messenger);
  void (*reset)(GObject* bridge);
} DaemonPart;

#endif
