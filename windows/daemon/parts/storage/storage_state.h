#ifndef FLUTTER_PLUGIN_DAEMON_STORAGE_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_STORAGE_STATE_H_

#include <winsock2.h>
#include <windows.h>

#include <optional>

#include "daemon/bridge/storage.g.h"

namespace daemon_plugin {
using daemon_storage::StorageMessage;

std::optional<StorageMessage> ReadStorage();
}

#endif
