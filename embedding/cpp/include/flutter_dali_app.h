// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef FLUTTER_TIZEN_EMBEDDING_CPP_INCLUDE_FLUTTER_DALI_APP_H_
#define FLUTTER_TIZEN_EMBEDDING_CPP_INCLUDE_FLUTTER_DALI_APP_H_

#if __has_include(<dali-ui-foundation/dali-ui-foundation.h>)

#include <app_control.h>
#include <dali-ui-foundation/dali-ui-foundation.h>
#include <dali/dali.h>

#if __has_include(<dali/devel-api/adaptor-framework/application.h>)
#include <dali/devel-api/adaptor-framework/application.h>
#else
// Tizen SDK .core rootstrap omits devel-api/application.h even though
// libdali2-adaptor.so exports Dali::Application (@SINCE_1_0.0 BaseHandle ABI).
namespace Dali {
class DALI_ADAPTOR_API Application : public BaseHandle {
 public:
  typedef Signal<void(DeviceStatus::Battery::Status)> LowBatterySignalType;
  typedef Signal<void(DeviceStatus::Memory::Status)> LowMemorySignalType;
  typedef Signal<void(Application)> AppSignalType;
  typedef Signal<void(Application, void*)> AppControlSignalType;

  static Application New(int* argc, char** argv[],
                         Dali::StringView stylesheet = "");
  Application();
  Application(const Application& application);
  Application& operator=(const Application& application);
  Application(Application&& rhs) noexcept;
  Application& operator=(Application&& rhs) noexcept;
  ~Application();

  void MainLoop();
  void Lower();
  void Quit();
  Window GetWindow();

  AppSignalType& InitSignal();
  AppSignalType& TerminateSignal();
  AppSignalType& PauseSignal();
  AppSignalType& ResumeSignal();
  AppControlSignalType& AppControlSignal();
  AppSignalType& LanguageChangedSignal();
  AppSignalType& RegionChangedSignal();
  LowMemorySignalType& LowMemorySignal();
};
}  // namespace Dali
#endif

#include <vector>

#include "flutter_dali_view.h"

// Base class for C++ DALi UI (dali-ui) applications hosting one or more
// embedded FlutterDaliView instances.
class FlutterDaliApp : public Dali::ConnectionTracker {
 public:
  FlutterDaliApp() = default;
  virtual ~FlutterDaliApp() = default;

  // Initializes DALi Application + UiConfig and enters DALi's main loop.
  int Run(int argc, char** argv);

  void Quit();

  Dali::Application& GetApplication() { return app_; }
  Dali::Window GetWindow() { return window_; }

 protected:
  // Called after DALi and UiConfig are initialized. Build the dali-ui scene
  // and attach FlutterDaliView instances here.
  virtual void OnCreate(Dali::Window window) {}

  virtual void OnResume();
  virtual void OnPause();
  virtual void OnTerminate();
  virtual void OnAppControlReceived(app_control_h app_control);
  virtual void OnLowMemory();
  virtual void OnLanguageChanged();
  virtual void OnRegionFormatChanged();

  // Registers a FlutterDaliView to receive automatic app lifecycle forwarding.
  void AttachFlutterView(FlutterDaliView* view);
  void DetachFlutterView(FlutterDaliView* view);

 private:
  void HandleInit(Dali::Application app);
  void HandleResume(Dali::Application app);
  void HandlePause(Dali::Application app);
  void HandleTerminate(Dali::Application app);
  void HandleAppControl(Dali::Application app, void* app_control);
  void HandleLowMemory(Dali::DeviceStatus::Memory::Status status);
  void HandleLanguageChanged(Dali::Application app);
  void HandleRegionChanged(Dali::Application app);

  Dali::Application app_;
  Dali::Window window_;
  std::vector<FlutterDaliView*> flutter_views_;
};

#endif  // __has_include(<dali-ui-foundation/dali-ui-foundation.h>)

#endif  // FLUTTER_TIZEN_EMBEDDING_CPP_INCLUDE_FLUTTER_DALI_APP_H_
