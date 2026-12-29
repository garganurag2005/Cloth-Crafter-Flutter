import 'dart:js_interop';

@JS('__FIREBASE_DEFAULTS__')
external set _defaults(JSObject settings);

// Firebase Auth restores a browser session during initializeApp, before
// FlutterFire's useAuthEmulator runs. Route that first request locally too.
void configureLocalAuth(String host) {
  _defaults =
      {
            'emulatorHosts': {'auth': '$host:9099'},
          }.jsify()
          as JSObject;
}

@JS('localStorage.getItem')
external JSString? _getItem(JSString key);
@JS('localStorage.setItem')
external void _setItem(JSString key, JSString value);
bool readPhotoBlock() => _getItem('cloth.photoBlocked'.toJS)?.toDart == 'yes';
void storePhotoBlock(bool value) =>
    _setItem('cloth.photoBlocked'.toJS, (value ? 'yes' : 'no').toJS);
@JS('window.open')
external void _openMap(JSString url, JSString target, JSString features);
void launchWebMap(String url) =>
    _openMap(url.toJS, '_blank'.toJS, 'noopener,noreferrer'.toJS);
