#include "daemon/identity/identity_bridge.h"

namespace daemon_plugin {
daemon_identity::ErrorOr<IdentityMessage> IdentityBridge::Read() {
  return IdentityMessage(App(), Hardware());
}
}
