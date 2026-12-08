#ifndef FLUTTER_PLUGIN_DAEMON_BACKGROUND_WORK_H_
#define FLUTTER_PLUGIN_DAEMON_BACKGROUND_WORK_H_

#include <functional>

namespace daemon_plugin {
bool RunInBackground(std::function<void()> work);
}

#endif
