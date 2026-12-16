#include "store_channels.h"

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <ShObjIdl.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Services.Store.h>

#include <memory>
#include <mutex>
#include <queue>
#include <string>
#include <utility>
#include <vector>

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;
using flutter::MethodChannel;
using flutter::MethodResult;
namespace Store = winrt::Windows::Services::Store;
using winrt::Windows::Foundation::AsyncStatus;

struct PendingResult {
  std::shared_ptr<MethodResult<EncodableValue>> result;
  bool is_error = false;
  bool not_implemented = false;
  std::string error_code;
  EncodableValue value;
};

std::mutex g_pending_mutex;
std::queue<PendingResult> g_pending;
HWND g_window = nullptr;
std::vector<std::unique_ptr<MethodChannel<EncodableValue>>> g_channels;

void PostResult(PendingResult pending) {
  {
    std::lock_guard<std::mutex> lock(g_pending_mutex);
    g_pending.push(std::move(pending));
  }
  if (g_window != nullptr) {
    PostMessageW(g_window, kStoreChannelsResultMessage, 0, 0);
  }
}

void PostSuccess(std::shared_ptr<MethodResult<EncodableValue>> result,
                 EncodableValue value) {
  PendingResult pending;
  pending.result = std::move(result);
  pending.value = std::move(value);
  PostResult(std::move(pending));
}

void PostError(std::shared_ptr<MethodResult<EncodableValue>> result,
               const std::string& code, const std::string& message) {
  PendingResult pending;
  pending.result = std::move(result);
  pending.is_error = true;
  pending.error_code = code;
  pending.value = EncodableValue(message);
  PostResult(std::move(pending));
}

std::wstring Utf8ToWide(const std::string& text) {
  if (text.empty()) return std::wstring();
  const int length = MultiByteToWideChar(
      CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0);
  std::wstring wide(static_cast<size_t>(length), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, text.data(),
                      static_cast<int>(text.size()), wide.data(), length);
  return wide;
}

std::string WideToUtf8(const std::wstring& text) {
  if (text.empty()) return std::string();
  const int length = WideCharToMultiByte(
      CP_UTF8, 0, text.data(), static_cast<int>(text.size()), nullptr, 0,
      nullptr, nullptr);
  std::string utf8(static_cast<size_t>(length), '\0');
  WideCharToMultiByte(CP_UTF8, 0, text.data(),
                      static_cast<int>(text.size()), utf8.data(), length,
                      nullptr, nullptr);
  return utf8;
}

std::string HStringToUtf8(const winrt::hstring& text) {
  return WideToUtf8(std::wstring(text));
}

const EncodableValue* FindArg(const EncodableMap& args, const char* key) {
  auto it = args.find(EncodableValue(key));
  return it == args.end() ? nullptr : &it->second;
}

std::string StringArg(const EncodableMap& args, const char* key) {
  const EncodableValue* value = FindArg(args, key);
  if (value == nullptr || !std::holds_alternative<std::string>(*value)) {
    return std::string();
  }
  return std::get<std::string>(*value);
}

// StoreContext for this app, associated with the owner window as
// desktop (Win32) apps must do before any UI-showing call. Throws
// winrt::hresult_error when the Store cannot answer (for example an
// unpackaged build without a Partner Center identity).
Store::StoreContext MakeStoreContext() {
  Store::StoreContext context = Store::StoreContext::GetDefault();
  auto initialize = context.as<IInitializeWithWindow>();
  winrt::check_hresult(initialize->Initialize(g_window));
  return context;
}

// Runs one StoreContext async operation and posts its converted result
// back to the platform thread. No coroutines: the Completed handler
// keeps this on the runner's C++17 settings.
template <typename Operation, typename Convert>
void RunStoreOperation(
    Operation operation,
    std::shared_ptr<MethodResult<EncodableValue>> result,
    Convert convert) {
  operation.Completed(
      [result, convert](const Operation& sender, AsyncStatus status) {
        try {
          if (status != AsyncStatus::Completed) {
            PostError(result, "STORE_UNAVAILABLE",
                      "Microsoft Store request did not complete");
            return;
          }
          PostSuccess(result, convert(sender.GetResults()));
        } catch (const winrt::hresult_error& error) {
          PostError(result, "STORE_UNAVAILABLE",
                    HStringToUtf8(error.message()));
        } catch (...) {
          PostError(result, "STORE_UNAVAILABLE",
                    "Microsoft Store request failed");
        }
      });
}

EncodableValue ProductToValue(const Store::StoreProduct& product) {
  EncodableMap value;
  value[EncodableValue("storeId")] =
      EncodableValue(HStringToUtf8(product.StoreId()));
  value[EncodableValue("title")] =
      EncodableValue(HStringToUtf8(product.Title()));
  value[EncodableValue("description")] =
      EncodableValue(HStringToUtf8(product.Description()));
  bool is_subscription = false;
  Store::StorePrice price = product.Price();
  for (const Store::StoreSku& sku : product.Skus()) {
    if (sku.IsSubscription()) {
      is_subscription = true;
      if (sku.Price() != nullptr) price = sku.Price();
      break;
    }
  }
  value[EncodableValue("isSubscription")] = EncodableValue(is_subscription);
  if (price != nullptr) {
    value[EncodableValue("formattedPrice")] =
        EncodableValue(HStringToUtf8(price.FormattedPrice()));
    // StorePrice exposes only formatted text, no numeric amount; the
    // Dart side parses rawPrice out of the formatted price.
    value[EncodableValue("rawPrice")] = EncodableValue(0.0);
    value[EncodableValue("currencyCode")] =
        EncodableValue(HStringToUtf8(price.CurrencyCode()));
  } else {
    value[EncodableValue("formattedPrice")] = EncodableValue(std::string());
    value[EncodableValue("rawPrice")] = EncodableValue(0.0);
    value[EncodableValue("currencyCode")] = EncodableValue(std::string());
  }
  return EncodableValue(value);
}

void HandleGetProducts(const EncodableMap& args,
                       std::shared_ptr<MethodResult<EncodableValue>> result) {
  std::vector<std::wstring> store_ids;
  const EncodableValue* ids = FindArg(args, "storeIds");
  if (ids != nullptr && std::holds_alternative<EncodableList>(*ids)) {
    for (const EncodableValue& id : std::get<EncodableList>(*ids)) {
      if (std::holds_alternative<std::string>(id)) {
        store_ids.push_back(Utf8ToWide(std::get<std::string>(id)));
      }
    }
  }
  if (store_ids.empty()) {
    PostError(std::move(result), "INVALID_ARGS", "storeIds is empty");
    return;
  }
  try {
    Store::StoreContext context = MakeStoreContext();
    auto kinds = winrt::single_threaded_vector<winrt::hstring>({L"Durable"});
    auto operation = context.GetAssociatedStoreProductsAsync(kinds);
    RunStoreOperation(
        operation, std::move(result),
        [store_ids](const Store::StoreProductQueryResult& query) {
          EncodableList products;
          auto owned = query.Products();
          for (const std::wstring& store_id : store_ids) {
            winrt::hstring key(store_id);
            if (owned.HasKey(key)) {
              products.push_back(ProductToValue(owned.Lookup(key)));
            }
          }
          return EncodableValue(products);
        });
  } catch (const winrt::hresult_error& error) {
    PostError(std::move(result), "STORE_UNAVAILABLE",
              HStringToUtf8(error.message()));
  }
}

void HandleRequestPurchase(
    const EncodableMap& args,
    std::shared_ptr<MethodResult<EncodableValue>> result) {
  const std::wstring store_id = Utf8ToWide(StringArg(args, "storeId"));
  if (store_id.empty()) {
    PostError(std::move(result), "INVALID_ARGS", "storeId is empty");
    return;
  }
  try {
    Store::StoreContext context = MakeStoreContext();
    auto operation = context.RequestPurchaseAsync(winrt::hstring(store_id));
    RunStoreOperation(
        operation, std::move(result),
        [](const Store::StorePurchaseResult& purchase) {
          const char* status = "unknown";
          switch (purchase.Status()) {
            case Store::StorePurchaseStatus::Succeeded:
              status = "succeeded";
              break;
            case Store::StorePurchaseStatus::AlreadyPurchased:
              status = "alreadyPurchased";
              break;
            case Store::StorePurchaseStatus::NotPurchased:
              status = "notPurchased";
              break;
            case Store::StorePurchaseStatus::NetworkError:
              status = "networkError";
              break;
            case Store::StorePurchaseStatus::ServerError:
              status = "serverError";
              break;
          }
          EncodableMap value;
          value[EncodableValue("status")] =
              EncodableValue(std::string(status));
          value[EncodableValue("extendedError")] = EncodableValue(
              static_cast<int64_t>(purchase.ExtendedError()));
          return EncodableValue(value);
        });
  } catch (const winrt::hresult_error& error) {
    PostError(std::move(result), "STORE_UNAVAILABLE",
              HStringToUtf8(error.message()));
  }
}

void HandleGetCustomerCollectionsId(
    const EncodableMap& args,
    std::shared_ptr<MethodResult<EncodableValue>> result) {
  const std::wstring ticket = Utf8ToWide(StringArg(args, "serviceTicket"));
  const std::wstring publisher_user_id =
      Utf8ToWide(StringArg(args, "publisherUserId"));
  if (ticket.empty() || publisher_user_id.empty()) {
    PostError(std::move(result), "INVALID_ARGS",
              "serviceTicket/publisherUserId is empty");
    return;
  }
  try {
    Store::StoreContext context = MakeStoreContext();
    auto operation = context.GetCustomerCollectionsIdAsync(
        winrt::hstring(ticket), winrt::hstring(publisher_user_id));
    RunStoreOperation(
        operation, std::move(result), [](const winrt::hstring& key) {
          return EncodableValue(HStringToUtf8(key));
        });
  } catch (const winrt::hresult_error& error) {
    PostError(std::move(result), "STORE_UNAVAILABLE",
              HStringToUtf8(error.message()));
  }
}

void HandleIsAvailable(std::shared_ptr<MethodResult<EncodableValue>> result) {
  try {
    MakeStoreContext();
    PostSuccess(std::move(result), EncodableValue(true));
  } catch (...) {
    PostSuccess(std::move(result), EncodableValue(false));
  }
}

}  // namespace

void RegisterStoreChannels(flutter::FlutterEngine* engine, HWND window) {
  g_window = window;
  auto channel = std::make_unique<MethodChannel<EncodableValue>>(
      engine->messenger(), "com.niarim.niarim/ms_store",
      &flutter::StandardMethodCodec::GetInstance());
  channel->SetMethodCallHandler(
      [](const flutter::MethodCall<EncodableValue>& call,
         std::unique_ptr<MethodResult<EncodableValue>> result) {
        std::shared_ptr<MethodResult<EncodableValue>> shared_result(
            std::move(result));
        EncodableMap args;
        if (call.arguments() != nullptr &&
            std::holds_alternative<EncodableMap>(*call.arguments())) {
          args = std::get<EncodableMap>(*call.arguments());
        }
        const std::string& method = call.method_name();
        if (method == "isAvailable") {
          HandleIsAvailable(std::move(shared_result));
        } else if (method == "getProducts") {
          HandleGetProducts(args, std::move(shared_result));
        } else if (method == "requestPurchase") {
          HandleRequestPurchase(args, std::move(shared_result));
        } else if (method == "getCustomerCollectionsId") {
          HandleGetCustomerCollectionsId(args, std::move(shared_result));
        } else {
          PendingResult pending;
          pending.result = std::move(shared_result);
          pending.not_implemented = true;
          PostResult(std::move(pending));
        }
      });
  g_channels.push_back(std::move(channel));
}

void DispatchStoreChannelResults() {
  std::queue<PendingResult> ready;
  {
    std::lock_guard<std::mutex> lock(g_pending_mutex);
    ready.swap(g_pending);
  }
  while (!ready.empty()) {
    PendingResult pending = std::move(ready.front());
    ready.pop();
    if (pending.not_implemented) {
      pending.result->NotImplemented();
    } else if (pending.is_error) {
      pending.result->Error(pending.error_code,
                            std::get<std::string>(pending.value));
    } else {
      pending.result->Success(pending.value);
    }
  }
}
