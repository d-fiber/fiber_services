#include "daemon/parts/storage/storage_state.h"

#include <errno.h>
#include <sys/statvfs.h>

#include <cstdint>

#include "daemon/core/byte_rounding.h"

static int64_t bytes_of_blocks(guint64 blocks, guint64 block_size) {
  if (block_size != 0 &&
      blocks > static_cast<guint64>(G_MAXINT64) / block_size) {
    return G_MAXINT64;
  }
  return static_cast<int64_t>(blocks * block_size);
}

DaemonStorageStorageMessage* daemon_storage_message_read() {
  struct statvfs volume;
  if (statvfs(g_get_user_data_dir(), &volume) != 0 &&
      statvfs(g_get_home_dir(), &volume) != 0) {
    g_debug("daemon: cannot read the data volume: %s",
            g_strerror(errno));
    return nullptr;
  }
  guint64 block_size = volume.f_frsize != 0 ? volume.f_frsize : volume.f_bsize;
  int64_t free_bytes = bytes_of_blocks(volume.f_bavail, block_size);
  return daemon_storage_storage_message_new(
      bytes_of_blocks(volume.f_blocks, block_size),
      daemon_round_down_bytes(free_bytes));
}
