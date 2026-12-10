// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "include/flutter_dali_app.h"

#if __has_include(<dali-ui-foundation/dali-ui-foundation.h>)

#include <algorithm>

#ifdef TIZEN_CORE
#include <tizen_core.h>
#endif

int FlutterDaliApp::Run(int argc, char** argv) {
#ifdef TIZEN_CORE
  tizen_core_init();
#endif

  app_ = Dali::Application::New(&argc, &argv);

  Dali::Ui::UiConfig config = Dali::Ui::UiConfig::New();
  config.Apply();

  app_.InitSignal().Connect(this, &FlutterDaliApp::HandleInit);
  app_.ResumeSignal().Connect(this, &FlutterDaliApp::HandleResume);
  app_.PauseSignal().Connect(this, &FlutterDaliApp::HandlePause);
  app_.TerminateSignal().Connect(this, &FlutterDaliApp::HandleTerminate);
  app_.AppControlSignal().Connect(this, &FlutterDaliApp::HandleAppControl);
  app_.LowMemorySignal().Connect(this, &FlutterDaliApp::HandleLowMemory);
  app_.LanguageChangedSignal().Connect(this,
                                       &FlutterDaliApp::HandleLanguageChanged);
  app_.RegionChangedSignal().Connect(this,
                                     &FlutterDaliApp::HandleRegionChanged);

  app_.MainLoop();

#ifdef TIZEN_CORE
  tizen_core_shutdown();
#endif
  return 0;
}

void FlutterDaliApp::Quit() {
  if (app_) {
    app_.Quit();
  }
}

void FlutterDaliApp::AttachFlutterView(FlutterDaliView* view) {
  if (!view) {
    return;
  }
  if (std::find(flutter_views_.begin(), flutter_views_.end(), view) ==
      flutter_views_.end()) {
    flutter_views_.push_back(view);
  }
}

void FlutterDaliApp::DetachFlutterView(FlutterDaliView* view) {
  flutter_views_.erase(
      std::remove(flutter_views_.begin(), flutter_views_.end(), view),
      flutter_views_.end());
}

void FlutterDaliApp::HandleInit(Dali::Application app) {
  window_ = app.GetWindow();
  OnCreate(window_);
}

void FlutterDaliApp::HandleResume(Dali::Application /*app*/) { OnResume(); }

void FlutterDaliApp::HandlePause(Dali::Application /*app*/) { OnPause(); }

void FlutterDaliApp::HandleTerminate(Dali::Application /*app*/) {
  OnTerminate();
}

void FlutterDaliApp::HandleAppControl(Dali::Application /*app*/,
                                      void* app_control) {
  OnAppControlReceived(static_cast<app_control_h>(app_control));
}

void FlutterDaliApp::HandleLowMemory(
    Dali::DeviceStatus::Memory::Status /*status*/) {
  OnLowMemory();
}

void FlutterDaliApp::HandleLanguageChanged(Dali::Application /*app*/) {
  OnLanguageChanged();
}

void FlutterDaliApp::HandleRegionChanged(Dali::Application /*app*/) {
  OnRegionFormatChanged();
}

void FlutterDaliApp::OnResume() {
  for (FlutterDaliView* view : flutter_views_) {
    if (view && view->IsRunning() && view->GetEngine()) {
      view->GetEngine()->NotifyAppIsResumed();
    }
  }
}

void FlutterDaliApp::OnPause() {
  for (FlutterDaliView* view : flutter_views_) {
    if (view && view->IsRunning() && view->GetEngine()) {
      view->GetEngine()->NotifyAppIsPaused();
    }
  }
}

void FlutterDaliApp::OnTerminate() {
  auto views = flutter_views_;
  flutter_views_.clear();
  for (FlutterDaliView* view : views) {
    if (view && view->IsRunning()) {
      if (view->GetEngine()) {
        view->GetEngine()->NotifyAppIsDetached();
      }
      view->Destroy();
    }
  }
}

void FlutterDaliApp::OnAppControlReceived(app_control_h app_control) {
  for (FlutterDaliView* view : flutter_views_) {
    if (view && view->IsRunning() && view->GetEngine()) {
      view->GetEngine()->NotifyAppControl(app_control);
    }
  }
}

void FlutterDaliApp::OnLowMemory() {
  for (FlutterDaliView* view : flutter_views_) {
    if (view && view->IsRunning() && view->GetEngine()) {
      view->GetEngine()->NotifyLowMemoryWarning();
    }
  }
}

void FlutterDaliApp::OnLanguageChanged() {
  for (FlutterDaliView* view : flutter_views_) {
    if (view && view->IsRunning() && view->GetEngine()) {
      view->GetEngine()->NotifyLocaleChange();
    }
  }
}

void FlutterDaliApp::OnRegionFormatChanged() {
  for (FlutterDaliView* view : flutter_views_) {
    if (view && view->IsRunning() && view->GetEngine()) {
      view->GetEngine()->NotifyLocaleChange();
    }
  }
}

#endif  // __has_include(<dali-ui-foundation/dali-ui-foundation.h>)
