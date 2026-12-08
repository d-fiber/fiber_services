#include "daemon/parts/storage/storage_state.h"

#include <cstdint>

#include <objbase.h>
#include <shlobj.h>
#include <knownfolders.h>

#include "daemon/core/byte_rounding.h"

namespace daemon_plugin {
std::optional<StorageMessage> ReadStorage() {
  PWSTR folder = nullptr;
  std::optional<StorageMessage> storage;
  if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr,
                                     &folder))) {
    ULARGE_INTEGER free_bytes{};
    ULARGE_INTEGER total_bytes{};
    if (GetDiskFreeSpaceExW(folder, &free_bytes, &total_bytes, nullptr)) {
      storage = StorageMessage(
          static_cast<int64_t>(total_bytes.QuadPart),
          RoundDownBytes(static_cast<int64_t>(free_bytes.QuadPart)));
    }
  }
  CoTaskMemFree(folder);
  return storage;
}
}
