#ifndef FLUTTER_PLUGIN_DAEMON_STORAGE_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_STORAGE_STATE_H_

#include <glib.h>

#include "daemon/bridge/storage.g.h"

DaemonStorageStorageMessage* daemon_storage_message_read();

#endif
