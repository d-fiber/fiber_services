#ifndef FLUTTER_PLUGIN_DAEMON_IDENTITY_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_IDENTITY_BRIDGE_H_

#include "daemon/identity/identity_state.h"

namespace daemon_plugin {
class IdentityBridge : public daemon_identity::IdentityHostApi {
 public:
  IdentityBridge() = default;

  IdentityBridge(const IdentityBridge&) = delete;
  IdentityBridge& operator=(const IdentityBridge&) = delete;

  daemon_identity::ErrorOr<IdentityMessage> Read() override;
};
}

#endif
