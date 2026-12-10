// Copyright 2026 Samsung Electronics Co., Ltd. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

#include "include/flutter_dali_view.h"

#if __has_include(<dali-ui-foundation/dali-ui-foundation.h>)

#include <algorithm>
#include <cmath>

#include "tizen_log.h"

FlutterDaliView::FlutterDaliView() = default;

FlutterDaliView::~FlutterDaliView() { Destroy(); }

void FlutterDaliView::EnsureImageView() {
  if (!image_view_) {
    image_view_ = Dali::Ui::ImageView::New();
    image_view_.SetFocusable(true);
  }
}

Dali::Ui::ImageView FlutterDaliView::GetView() {
  EnsureImageView();
  return image_view_;
}

void FlutterDaliView::SetEngine(std::unique_ptr<FlutterEngine> engine) {
  if (IsRunning()) {
    TizenLog::Error("Cannot replace engine while FlutterDaliView is running.");
    return;
  }
  engine_ = std::move(engine);
}

bool FlutterDaliView::RunEngine(int32_t width, int32_t height) {
  if (IsRunning()) {
    TizenLog::Error("The FlutterDaliView engine is already running.");
    return false;
  }

  EnsureImageView();

  if (!engine_) {
    engine_ = FlutterEngine::Create(dart_entrypoint_, {}, ui_thread_policy_);
    if (!engine_) {
      TizenLog::Error("Could not create a Flutter engine.");
      return false;
    }
  }

  if (!engine_->ValidateArguments()) {
    return false;
  }

  if (width <= 0) {
    float req_w = image_view_.GetRequestedWidth();
    if (req_w > 0.0f) {
      width = static_cast<int32_t>(std::lround(req_w));
    }
  }
  if (height <= 0) {
    float req_h = image_view_.GetRequestedHeight();
    if (req_h > 0.0f) {
      height = static_cast<int32_t>(std::lround(req_h));
    }
  }

  Dali::Window default_window = Dali::UiContext::Get().GetDefaultWindow();
  if ((width <= 0 || height <= 0) && default_window) {
    Dali::PositionSize pos_size = default_window.GetPositionSize();
    if (width <= 0) {
      width = pos_size.width;
    }
    if (height <= 0) {
      height = pos_size.height;
    }
  }

  FlutterDesktopViewProperties view_prop = {};
  view_prop.width = width;
  view_prop.height = height;
  view_prop.user_pixel_ratio =
      user_pixel_ratio_ < 0.0 ? 0.0 : user_pixel_ratio_;
  view_prop.default_window_id =
      default_window ? static_cast<uintptr_t>(default_window.GetNativeId()) : 0;

  view_ =
      FlutterDesktopViewCreateFromDali(view_prop, engine_->RelinquishEngine());
  if (!view_) {
    TizenLog::Error("Could not launch a Flutter DALi view.");
    engine_.reset();
    return false;
  }

  width_ = std::max<int32_t>(1, width);
  height_ = std::max<int32_t>(1, height);

  BindNativeImage();
  RegisterEventHandlers();
  return true;
}

void FlutterDaliView::Destroy() {
  if (pending_resize_timer_) {
    pending_resize_timer_.Stop();
    pending_resize_timer_.Reset();
  }
  if (!IsRunning()) {
    return;
  }
  // Release DALi's reference to the NativeImageInterface before shutting down
  // the embedder view.
  if (image_view_) {
    image_view_.SetResourceUrl(Dali::String());
  }
  FlutterDesktopViewDestroy(view_);
  view_ = nullptr;
  engine_.reset();
}

void FlutterDaliView::Resize(int32_t width, int32_t height) {
  if (!IsRunning()) {
    return;
  }
  const int32_t new_w = std::max<int32_t>(1, width);
  const int32_t new_h = std::max<int32_t>(1, height);
  if (new_w == width_ && new_h == height_) {
    return;
  }
  width_ = new_w;
  height_ = new_h;
  FlutterDesktopViewResize(view_, width_, height_);
  BindNativeImage();
}

FlutterDesktopPluginRegistrarRef FlutterDaliView::GetRegistrarForPlugin(
    const std::string& plugin_name) {
  return engine_ ? engine_->GetRegistrarForPlugin(plugin_name) : nullptr;
}

FlutterDesktopMessengerRef FlutterDaliView::GetMessenger() const {
  return engine_ ? engine_->GetMessenger() : nullptr;
}

void FlutterDaliView::BindNativeImage() {
  if (!view_ || !image_view_) {
    return;
  }
  auto* native_image = static_cast<Dali::NativeImageInterface*>(
      FlutterDesktopViewGetNativeHandle(view_));
  if (!native_image) {
    TizenLog::Error("FlutterDesktopViewGetNativeHandle returned null.");
    return;
  }
  Dali::Ui::ImageUrl image_url = Dali::Ui::ImageUrlUtils::GenerateUrl(
      Dali::NativeImageInterfacePtr(native_image), /*preMultiplied=*/true);
  image_view_.SetResourceUrl(image_url);
}

void FlutterDaliView::RegisterEventHandlers() {
  if (handlers_registered_ || !image_view_) {
    return;
  }
  handlers_registered_ = true;

  image_view_.LayoutFinishedSignal().Connect(
      this, &FlutterDaliView::OnLayoutFinished);
  image_view_.TouchEventSignal().Connect(this, &FlutterDaliView::OnTouch);
  image_view_.KeyEventSignal().Connect(this, &FlutterDaliView::OnKey);
  image_view_.FocusChangedSignal().Connect(this,
                                           &FlutterDaliView::OnFocusChanged);
}

void FlutterDaliView::OnLayoutFinished(Dali::Ui::View /*view*/,
                                       Dali::Ui::LayoutRect bounds) {
  if (!IsRunning()) {
    return;
  }
  const int32_t arranged_w = static_cast<int32_t>(std::lround(bounds.width));
  const int32_t arranged_h = static_cast<int32_t>(std::lround(bounds.height));
  if (arranged_w <= 0 || arranged_h <= 0 ||
      (arranged_w == width_ && arranged_h == height_)) {
    return;
  }
  // Defer Resize() (which calls image_view_.SetResourceUrl()) out of
  // LayoutFinished to event time so DALi's LayoutController never parks the
  // invalidation.
  pending_width_ = arranged_w;
  pending_height_ = arranged_h;
  if (!pending_resize_timer_) {
    pending_resize_timer_ = Dali::Timer::New(1);
    pending_resize_timer_.TickSignal().Connect(
        this, &FlutterDaliView::OnPendingResizeTick);
  }
  pending_resize_timer_.Start();
}

bool FlutterDaliView::OnPendingResizeTick() {
  if (IsRunning() && pending_width_ > 0 && pending_height_ > 0) {
    Resize(pending_width_, pending_height_);
  }
  return false;
}

bool FlutterDaliView::OnTouch(Dali::Actor /*actor*/, Dali::TouchEvent touch) {
  if (!IsRunning() || touch.GetPointCount() == 0) {
    return false;
  }

  const uint32_t timestamp = touch.GetTime();
  if (timestamp == last_touch_time_) {
    return false;
  }
  last_touch_time_ = timestamp;

  for (uint32_t i = 0; i < touch.GetPointCount(); ++i) {
    const Dali::PointState::Type state = touch.GetState(i);
    FlutterDesktopPointerEventType type;
    switch (state) {
      case Dali::PointState::DOWN:
        if (i == 0) {
          Dali::Ui::FocusManager::Get().SetCurrentFocusView(image_view_);
        }
        type = kMouseDown;
        break;
      case Dali::PointState::UP:
      case Dali::PointState::INTERRUPTED:
        type = kMouseUp;
        break;
      case Dali::PointState::MOTION:
        type = kMouseMove;
        break;
      default:
        continue;
    }

    const Dali::Vector2 pos = touch.GetLocalPosition(i);
    FlutterDesktopViewOnPointerEvent(view_, type, pos.x, pos.y, timestamp,
                                     touch.GetDeviceId(i));
  }
  return true;
}

bool FlutterDaliView::OnKey(Dali::Ui::View /*view*/, Dali::KeyEvent key) {
  if (!IsRunning() || !FlutterDesktopViewIsFocused(view_)) {
    return false;
  }
  const bool is_down = (key.GetState() == Dali::KeyEvent::DOWN);
  FlutterDesktopViewOnKeyEvent(
      view_, key.GetDeviceName().CStr(),
      static_cast<uint32_t>(key.GetDeviceClass()),
      static_cast<uint32_t>(key.GetDeviceSubclass()), key.GetKeyName().CStr(),
      key.GetKeyString().CStr(), static_cast<uint32_t>(key.GetKeyModifier()),
      static_cast<uint32_t>(key.GetKeyCode()), key.GetTime(), is_down);
  return true;
}

void FlutterDaliView::OnFocusChanged(Dali::Ui::View /*view*/, bool focused) {
  if (IsRunning()) {
    FlutterDesktopViewSetFocus(view_, focused);
  }
}

#endif  // __has_include(<dali-ui-foundation/dali-ui-foundation.h>)
