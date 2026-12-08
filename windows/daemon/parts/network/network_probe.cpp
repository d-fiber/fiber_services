#include "daemon/parts/network/network_probe.h"

#include <winhttp.h>

#include <memory>

#include "daemon/core/text.h"

namespace daemon_plugin {
namespace {
constexpr wchar_t kDefaultProbeUrl[] =
    L"http://www.msftconnecttest.com/connecttest.txt";

constexpr char kDefaultProbeBody[] = "Microsoft Connect Test";

constexpr wchar_t kProbeAgent[] = L"FiberDaemon";

constexpr wchar_t kProbeHeaders[] =
    L"Cache-Control: no-cache, no-store\r\nPragma: no-cache\r\n";

constexpr size_t kMaxProbeBody = 512;

constexpr DWORD kNetworkAuthenticationRequired = 511;

struct InternetHandleCloser {
  void operator()(HINTERNET handle) const { WinHttpCloseHandle(handle); }
};

using InternetHandle = std::unique_ptr<void, InternetHandleCloser>;

InternetHandle OpenSession() {
  HINTERNET session =
      WinHttpOpen(kProbeAgent, WINHTTP_ACCESS_TYPE_AUTOMATIC_PROXY,
                  WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0);
  if (session == nullptr) {
    session = WinHttpOpen(kProbeAgent, WINHTTP_ACCESS_TYPE_DEFAULT_PROXY,
                          WINHTTP_NO_PROXY_NAME, WINHTTP_NO_PROXY_BYPASS, 0);
  }
  return InternetHandle(session);
}

ProbeVerdict LastErrorVerdict() {
  return VerdictOfError(GetLastError());
}
}

std::wstring ProbeAddress(const std::optional<std::wstring>& custom_url,
                          ULONGLONG unique_value) {
  if (!custom_url || custom_url->empty()) {
    return kDefaultProbeUrl;
  }
  std::wstring address = custom_url->substr(0, custom_url->find(L'#'));
  address += address.find(L'?') == std::wstring::npos ? L"?" : L"&";
  address += L"_probe=";
  address += std::to_wstring(unique_value);
  return address;
}

ProbeVerdict VerdictOfResponse(DWORD status,
                               std::string_view body,
                               bool is_custom) {
  if ((status >= 300 && status < 400) ||
      status == kNetworkAuthenticationRequired) {
    return ProbeVerdict::kCaptive;
  }
  if (is_custom) {
    if (status == 204 || (status == 200 && body.empty())) {
      return ProbeVerdict::kOnline;
    }
    return status == 200 ? ProbeVerdict::kCaptive
                         : ProbeVerdict::kInconclusive;
  }
  if (status == 200) {
    return Trim(body) == kDefaultProbeBody ? ProbeVerdict::kOnline
                                           : ProbeVerdict::kCaptive;
  }
  return ProbeVerdict::kInconclusive;
}

ProbeVerdict VerdictOfError(DWORD error) {
  switch (error) {
    case ERROR_WINHTTP_SECURE_FAILURE:
    case ERROR_WINHTTP_SECURE_CERT_DATE_INVALID:
    case ERROR_WINHTTP_SECURE_CERT_CN_INVALID:
    case ERROR_WINHTTP_SECURE_INVALID_CA:
    case ERROR_WINHTTP_SECURE_CERT_REV_FAILED:
    case ERROR_WINHTTP_SECURE_CHANNEL_ERROR:
    case ERROR_WINHTTP_SECURE_INVALID_CERT:
    case ERROR_WINHTTP_SECURE_CERT_REVOKED:
    case ERROR_WINHTTP_CLIENT_AUTH_CERT_NEEDED:
    case ERROR_WINHTTP_INVALID_URL:
    case ERROR_WINHTTP_UNRECOGNIZED_SCHEME:
      return ProbeVerdict::kInconclusive;
    default:
      return ProbeVerdict::kFailed;
  }
}

ProbeVerdict RunProbe(const std::wstring& address, bool is_custom) {
  URL_COMPONENTS parts{};
  parts.dwStructSize = static_cast<DWORD>(sizeof(parts));
  parts.dwSchemeLength = static_cast<DWORD>(-1);
  parts.dwHostNameLength = static_cast<DWORD>(-1);
  parts.dwUrlPathLength = static_cast<DWORD>(-1);
  parts.dwExtraInfoLength = static_cast<DWORD>(-1);
  if (!WinHttpCrackUrl(address.c_str(), 0, 0, &parts) ||
      parts.dwHostNameLength == 0) {
    return ProbeVerdict::kInconclusive;
  }
  const std::wstring host(parts.lpszHostName, parts.dwHostNameLength);
  std::wstring path(parts.lpszUrlPath == nullptr ? L"" : parts.lpszUrlPath,
                    parts.lpszUrlPath == nullptr ? 0 : parts.dwUrlPathLength);
  if (path.empty()) {
    path = L"/";
  }
  if (parts.lpszExtraInfo != nullptr) {
    path.append(parts.lpszExtraInfo, parts.dwExtraInfoLength);
  }

  const InternetHandle session = OpenSession();
  if (!session) {
    return LastErrorVerdict();
  }
  const int timeout = static_cast<int>(kProbeTimeoutMs);
  WinHttpSetTimeouts(session.get(), timeout, timeout, timeout, timeout);

  const InternetHandle connection(
      WinHttpConnect(session.get(), host.c_str(), parts.nPort, 0));
  if (!connection) {
    return LastErrorVerdict();
  }
  const DWORD request_flags = static_cast<DWORD>(
      WINHTTP_FLAG_REFRESH |
      (parts.nScheme == INTERNET_SCHEME_HTTPS ? WINHTTP_FLAG_SECURE : 0));
  const InternetHandle request(WinHttpOpenRequest(
      connection.get(), L"GET", path.c_str(), nullptr, WINHTTP_NO_REFERER,
      WINHTTP_DEFAULT_ACCEPT_TYPES, request_flags));
  if (!request) {
    return LastErrorVerdict();
  }
  DWORD disabled_features = WINHTTP_DISABLE_COOKIES |
                            WINHTTP_DISABLE_REDIRECTS |
                            WINHTTP_DISABLE_AUTHENTICATION |
                            WINHTTP_DISABLE_KEEP_ALIVE;
  WinHttpSetOption(request.get(), WINHTTP_OPTION_DISABLE_FEATURE,
                   &disabled_features,
                   static_cast<DWORD>(sizeof(disabled_features)));

  if (!WinHttpSendRequest(request.get(), kProbeHeaders,
                          static_cast<DWORD>(-1), WINHTTP_NO_REQUEST_DATA, 0,
                          0, 0) ||
      !WinHttpReceiveResponse(request.get(), nullptr)) {
    return LastErrorVerdict();
  }

  DWORD status = 0;
  DWORD status_size = static_cast<DWORD>(sizeof(status));
  if (!WinHttpQueryHeaders(request.get(),
                           WINHTTP_QUERY_STATUS_CODE | WINHTTP_QUERY_FLAG_NUMBER,
                           WINHTTP_HEADER_NAME_BY_INDEX, &status, &status_size,
                           WINHTTP_NO_HEADER_INDEX)) {
    return LastErrorVerdict();
  }

  std::string body;
  char chunk[256];
  while (body.size() < kMaxProbeBody) {
    DWORD read = 0;
    if (!WinHttpReadData(request.get(), chunk,
                         static_cast<DWORD>(sizeof(chunk)), &read)) {
      return LastErrorVerdict();
    }
    if (read == 0) {
      break;
    }
    body.append(chunk, read);
  }
  return VerdictOfResponse(status, body, is_custom);
}
}
