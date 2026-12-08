#ifndef FLUTTER_PLUGIN_DAEMON_REGION_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_REGION_STATE_H_

#include <winsock2.h>
#include <windows.h>

#include "daemon/bridge/region.g.h"

namespace daemon_plugin {
using daemon_region::RegionMessage;

RegionMessage ReadRegion();
}

#endif
