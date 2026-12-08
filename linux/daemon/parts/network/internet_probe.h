#ifndef FLUTTER_PLUGIN_DAEMON_INTERNET_PROBE_H_
#define FLUTTER_PLUGIN_DAEMON_INTERNET_PROBE_H_

#include <gio/gio.h>

#include "daemon/parts/network/probe_rules.h"

typedef void (*DaemonInternetProbeDone)(DaemonProbeVerdict verdict,
                                        gpointer user_data);

GCancellable* daemon_internet_probe_start(const DaemonProbeTarget* target,
                                          DaemonInternetProbeDone done,
                                          gpointer user_data);

#endif
