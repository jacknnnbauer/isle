#ifndef ISLE_STUB_CLOUD_FIRESTORE_H_
#define ISLE_STUB_CLOUD_FIRESTORE_H_

#include <flutter_plugin_registrar.h>

// Sign-in sync is not part of the desktop build, see windows/CMakeLists.txt.
inline void CloudFirestorePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {}

#endif
