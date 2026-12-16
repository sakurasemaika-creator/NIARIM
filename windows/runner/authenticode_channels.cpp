#include "authenticode_channels.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <softpub.h>
#include <wincrypt.h>
#include <wintrust.h>

#include <cwchar>
#include <memory>
#include <string>
#include <variant>
#include <vector>

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;
using flutter::MethodChannel;
using flutter::MethodResult;

std::unique_ptr<MethodChannel<EncodableValue>> g_channel;

constexpr wchar_t kBootstrapperFileName[] =
    L"MicrosoftEdgeWebview2Setup.exe";
constexpr wchar_t kMicrosoftCorporation[] = L"Microsoft Corporation";

std::wstring Utf8ToWide(const std::string& text) {
  if (text.empty()) return std::wstring();
  const int length = MultiByteToWideChar(
      CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
  if (length <= 0) return std::wstring();
  std::wstring wide(static_cast<size_t>(length), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, text.data(),
                      static_cast<int>(text.size()), wide.data(), length);
  return wide;
}

// Directory containing the running executable, without a trailing
// separator. Empty on failure.
std::wstring ExecutableDirectory() {
  std::vector<wchar_t> buffer(MAX_PATH);
  for (;;) {
    const DWORD length = GetModuleFileNameW(
        nullptr, buffer.data(), static_cast<DWORD>(buffer.size()));
    if (length == 0) return std::wstring();
    if (length < buffer.size()) {
      std::wstring path(buffer.data(), length);
      const size_t separator = path.find_last_of(L"\\/");
      if (separator == std::wstring::npos) return std::wstring();
      return path.substr(0, separator);
    }
    buffer.resize(buffer.size() * 2);
  }
}

// Absolute form of |path| with "." / ".." segments resolved, so a path
// that merely spells the executable directory differently (or escapes
// it with "..") cannot pass the directory comparison below.
std::wstring FullPath(const std::wstring& path) {
  const DWORD length = GetFullPathNameW(path.c_str(), 0, nullptr, nullptr);
  if (length == 0) return std::wstring();
  std::vector<wchar_t> buffer(length);
  const DWORD written =
      GetFullPathNameW(path.c_str(), length, buffer.data(), nullptr);
  if (written == 0 || written >= length) return std::wstring();
  return std::wstring(buffer.data(), written);
}

// True only for the bundled bootstrapper itself: the exact file name
// directly inside the executable directory. This keeps the channel
// from becoming a general-purpose signature oracle for arbitrary
// paths, and pins verification to the file Dart is about to execute.
bool IsBundledBootstrapperPath(const std::wstring& path) {
  const std::wstring full = FullPath(path);
  const std::wstring exe_dir = ExecutableDirectory();
  if (full.empty() || exe_dir.empty()) return false;
  const size_t separator = full.find_last_of(L"\\/");
  if (separator == std::wstring::npos) return false;
  const std::wstring directory = full.substr(0, separator);
  const std::wstring file_name = full.substr(separator + 1);
  return _wcsicmp(file_name.c_str(), kBootstrapperFileName) == 0 &&
         _wcsicmp(directory.c_str(), exe_dir.c_str()) == 0;
}

// WinVerifyTrust with the generic Authenticode policy: validates the
// embedded signature, the certificate chain to a trusted root and the
// signing timestamp. Revocation is not checked (WTD_REVOKE_NONE)
// because the bootstrapper is needed exactly on machines that may be
// offline or have no cached CRL, and a failed revocation lookup would
// otherwise block a genuine Microsoft installer; chain trust plus the
// signer identity check below still reject substituted binaries.
bool WinVerifyTrustOk(const std::wstring& path) {
  WINTRUST_FILE_INFO file_info = {};
  file_info.cbStruct = sizeof(file_info);
  file_info.pcwszFilePath = path.c_str();

  WINTRUST_DATA trust_data = {};
  trust_data.cbStruct = sizeof(trust_data);
  trust_data.dwUIChoice = WTD_UI_NONE;
  trust_data.fdwRevocationChecks = WTD_REVOKE_NONE;
  trust_data.dwUnionChoice = WTD_CHOICE_FILE;
  trust_data.pFile = &file_info;
  trust_data.dwStateAction = WTD_STATEACTION_VERIFY;
  trust_data.dwProvFlags = WTD_SAFER_FLAG;

  GUID policy = WINTRUST_ACTION_GENERIC_VERIFY_V2;
  const LONG status = WinVerifyTrust(nullptr, &policy, &trust_data);

  trust_data.dwStateAction = WTD_STATEACTION_CLOSE;
  WinVerifyTrust(nullptr, &policy, &trust_data);
  return status == ERROR_SUCCESS;
}

bool CertificateAttributeEquals(PCCERT_CONTEXT cert, const char* oid) {
  wchar_t buffer[256] = {};
  const DWORD length = CertGetNameStringW(
      cert, CERT_NAME_ATTR_TYPE, 0,
      const_cast<void*>(static_cast<const void*>(oid)), buffer,
      static_cast<DWORD>(sizeof(buffer) / sizeof(buffer[0])));
  // CertGetNameStringW returns the character count including the null
  // terminator, and 1 (just the terminator) when the attribute is
  // absent.
  if (length <= 1) return false;
  return _wcsicmp(buffer, kMicrosoftCorporation) == 0;
}

// The signer certificate embedded in the file must be issued to
// Microsoft Corporation (both CN and O). WinVerifyTrust alone would
// accept any binary signed by any trusted publisher, which is not
// enough for an installer NIARIM executes on the user's behalf.
bool SignerIsMicrosoftCorporation(const std::wstring& path) {
  DWORD encoding = 0;
  DWORD content_type = 0;
  DWORD format_type = 0;
  HCERTSTORE store = nullptr;
  HCRYPTMSG message = nullptr;
  if (!CryptQueryObject(CERT_QUERY_OBJECT_FILE, path.c_str(),
                        CERT_QUERY_CONTENT_FLAG_PKCS7_SIGNED_EMBED,
                        CERT_QUERY_FORMAT_FLAG_BINARY, 0, &encoding,
                        &content_type, &format_type, &store, &message,
                        nullptr)) {
    return false;
  }

  bool ok = false;
  DWORD signer_info_size = 0;
  if (CryptMsgGetParam(message, CMSG_SIGNER_CERT_INFO_PARAM, 0, nullptr,
                       &signer_info_size) &&
      signer_info_size > 0) {
    std::vector<BYTE> signer_info_buffer(signer_info_size);
    if (CryptMsgGetParam(message, CMSG_SIGNER_CERT_INFO_PARAM, 0,
                         signer_info_buffer.data(), &signer_info_size)) {
      const CERT_INFO* signer_info =
          reinterpret_cast<const CERT_INFO*>(signer_info_buffer.data());
      PCCERT_CONTEXT cert = CertFindCertificateInStore(
          store, encoding, 0, CERT_FIND_SUBJECT_CERT, signer_info, nullptr);
      if (cert != nullptr) {
        ok = CertificateAttributeEquals(cert, szOID_COMMON_NAME) &&
             CertificateAttributeEquals(cert, szOID_ORGANIZATION_NAME);
        CertFreeCertificateContext(cert);
      }
    }
  }
  CryptMsgClose(message);
  CertCloseStore(store, 0);
  return ok;
}

bool VerifyMicrosoftSignature(const std::wstring& path) {
  return IsBundledBootstrapperPath(path) && WinVerifyTrustOk(path) &&
         SignerIsMicrosoftCorporation(path);
}

}  // namespace

void RegisterAuthenticodeChannels(flutter::FlutterEngine* engine) {
  g_channel = std::make_unique<MethodChannel<EncodableValue>>(
      engine->messenger(), "com.niarim.niarim/authenticode",
      &flutter::StandardMethodCodec::GetInstance());
  g_channel->SetMethodCallHandler(
      [](const flutter::MethodCall<EncodableValue>& call,
         std::unique_ptr<MethodResult<EncodableValue>> result) {
        if (call.method_name() != "verifyMicrosoftSignature") {
          result->NotImplemented();
          return;
        }
        // Fail closed: malformed arguments answer false, never an
        // error the caller might mishandle into executing the file.
        bool verified = false;
        const EncodableMap* arguments =
            call.arguments() == nullptr
                ? nullptr
                : std::get_if<EncodableMap>(call.arguments());
        if (arguments != nullptr) {
          const auto path_it = arguments->find(EncodableValue("path"));
          if (path_it != arguments->end()) {
            if (const std::string* path =
                    std::get_if<std::string>(&path_it->second)) {
              // WinVerifyTrust on a ~2 MB installer is fast enough to
              // run synchronously on the platform thread; this only
              // happens when the user taps the install button.
              verified = VerifyMicrosoftSignature(Utf8ToWide(*path));
            }
          }
        }
        result->Success(EncodableValue(verified));
      });
}
