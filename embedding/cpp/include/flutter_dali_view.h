// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#ifndef FLUTTER_TIZEN_EMBEDDING_CPP_INCLUDE_FLUTTER_DALI_VIEW_H_
#define FLUTTER_TIZEN_EMBEDDING_CPP_INCLUDE_FLUTTER_DALI_VIEW_H_

#if __has_include(<dali-ui-foundation/dali-ui-foundation.h>)

#include <dali-ui-foundation/dali-ui-foundation.h>
#include <dali/dali.h>
#include <dali/public-api/adaptor-framework/timer.h>
#include <flutter/plugin_registry.h>
#include <flutter_tizen.h>

#include <cstdint>
#include <memory>
#include <string>

#include "flutter_engine.h"

// Hosts a Flutter engine inside a native DALi UI (dali-ui) ImageView backed by
// a zero-copy Dali::NativeImageInterface surface queue.
class FlutterDaliView : public flutter::PluginRegistry,
                        public Dali::ConnectionTracker {
 public:
  FlutterDaliView();
  ~FlutterDaliView() override;

  FlutterDaliView(const FlutterDaliView&) = delete;
  FlutterDaliView& operator=(const FlutterDaliView&) = delete;

  // Starts the Flutter engine and attaches its zero-copy native image surface
  // to the underlying Dali::Ui::ImageView.
  //
  // If width or height is <= 0, falls back to the view's requested size or the
  // default DALi window size.
  bool RunEngine(int32_t width = 0, int32_t height = 0);

  // Shuts down the running Flutter view and its engine.
  void Destroy();

  // Resizes the Flutter view and re-binds its native image URL.
  void Resize(int32_t width, int32_t height);

  bool IsRunning() const { return view_ != nullptr; }

  // Returns the underlying Dali::Ui::ImageView for adding to dali-ui layouts.
  // Lazily creates the ImageView so FlutterDaliView can be safely declared as a
  // member before Dali::Application::New() runs.
  Dali::Ui::ImageView GetView();
  operator Dali::Ui::View() { return GetView(); }

  // Optional engine configuration before RunEngine().
  void SetEngine(std::unique_ptr<FlutterEngine> engine);
  FlutterEngine* GetEngine() const { return engine_.get(); }

  void SetDartEntrypoint(const std::string& entrypoint) {
    dart_entrypoint_ = entrypoint;
  }
  void SetUserPixelRatio(double pixel_ratio) {
    user_pixel_ratio_ = pixel_ratio;
  }
  void SetUIThreadPolicy(FlutterDesktopUIThreadPolicy policy) {
    ui_thread_policy_ = policy;
  }

  // |flutter::PluginRegistry|
  FlutterDesktopPluginRegistrarRef GetRegistrarForPlugin(
      const std::string& plugin_name) override;

  FlutterDesktopMessengerRef GetMessenger() const;

 private:
  void EnsureImageView();
  void BindNativeImage();
  void RegisterEventHandlers();
  void OnLayoutFinished(Dali::Ui::View view, Dali::Ui::LayoutRect bounds);
  bool OnPendingResizeTick();
  bool OnTouch(Dali::Actor actor, Dali::TouchEvent touch);
  bool OnKey(Dali::Ui::View view, Dali::KeyEvent key);
  void OnFocusChanged(Dali::Ui::View view, bool focused);

  Dali::Ui::ImageView image_view_;
  Dali::Timer pending_resize_timer_;
  std::unique_ptr<FlutterEngine> engine_;
  FlutterDesktopViewRef view_ = nullptr;

  std::string dart_entrypoint_;
  double user_pixel_ratio_ = 1.0;
  FlutterDesktopUIThreadPolicy ui_thread_policy_ =
      FlutterDesktopUIThreadPolicy::kDefault;

  int32_t width_ = 0;
  int32_t height_ = 0;
  int32_t pending_width_ = 0;
  int32_t pending_height_ = 0;
  uint32_t last_touch_time_ = 0;
  bool handlers_registered_ = false;
};

#endif  // __has_include(<dali-ui-foundation/dali-ui-foundation.h>)

#endif  // FLUTTER_TIZEN_EMBEDDING_CPP_INCLUDE_FLUTTER_DALI_VIEW_H_
