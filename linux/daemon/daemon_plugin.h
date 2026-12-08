#ifndef FLUTTER_PLUGIN_DAEMON_PLUGIN_H_
#define FLUTTER_PLUGIN_DAEMON_PLUGIN_H_

#include <flutter_linux/flutter_linux.h>

G_BEGIN_DECLS

typedef struct _DaemonPlugin DaemonPlugin;
typedef struct {
  GObjectClass parent_class;
} DaemonPluginClass;

GType daemon_plugin_get_type();

void daemon_plugin_register_with_registrar(FlPluginRegistrar* registrar);

G_END_DECLS

#endif
