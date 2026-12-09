@JS()
library;

import 'dart:js_interop';

// Global helpers defined in web/index.html, backed by window.nostr (NIP-07).
@JS('getPublicKey')
external JSPromise<JSString> _getPublicKey();

@JS('signSchnorr')
external JSPromise<JSString> _signSchnorr(String msg);

Future<String> getPublicKeyAsync() async {
  return (await _getPublicKey().toDart).toDart;
}

Future<String> signSchnorrAsync(String msg) async {
  return (await _signSchnorr(msg).toDart).toDart;
}
