#ifndef ISLE_STUB_FIREBASE_CORE_H_
#define ISLE_STUB_FIREBASE_CORE_H_

#include <flutter_plugin_registrar.h>

// Sign-in sync is not part of the desktop build, see windows/CMakeLists.txt.
inline void FirebaseCorePluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {}

#endif
