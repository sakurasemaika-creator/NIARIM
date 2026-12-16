#ifndef RUNNER_STORE_CHANNELS_H_
#define RUNNER_STORE_CHANNELS_H_

#include <windows.h>

#include <flutter/flutter_engine.h>

// Registers the Microsoft Store MethodChannel for the Windows build:
//   com.niarim.niarim/ms_store
//     isAvailable() -> bool
//     getProducts({storeIds}) -> [{storeId, title, description,
//       formattedPrice, rawPrice, currencyCode, isSubscription}]
//     requestPurchase({storeId}) -> {status, extendedError}
//     getCustomerCollectionsId({serviceTicket, publisherUserId}) -> key
// Backed by Windows.Services.Store StoreContext. Prices and the
// purchase dialog come from the Store; entitlement is verified by the
// backend from the collections ID, never from this channel's answer.
// Results are posted back to |window| and delivered when FlutterWindow
// forwards kStoreChannelsResultMessage to DispatchStoreChannelResults
// on the platform thread (same pattern as media_channels).
constexpr UINT kStoreChannelsResultMessage = WM_APP + 0x4a;

void RegisterStoreChannels(flutter::FlutterEngine* engine, HWND window);
void DispatchStoreChannelResults();

#endif  // RUNNER_STORE_CHANNELS_H_
