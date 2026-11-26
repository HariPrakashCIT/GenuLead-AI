#pragma once
#include <cmath>
#include <cstdint>

struct Imu { float ax, ay, az, gx, gy, gz; };
struct Reading {
  char session[37];
  int64_t utcMs, monoMs;
  uint16_t heel, ball, toe;
  Imu thigh, shank;
  float knee_angle;
  uint32_t step_count;
};

inline float wrapDegrees(float value) {
  while (value > 180) value -= 360;
  while (value < -180) value += 360;
  return value;
}

// Mount both boards with matching axes: X forward, Y along the flexion axis.
// Pitch is fused separately for thigh and shank; gyro uses deg/s, dt seconds.
class PitchFilter {
  float pitch_ = 0;
  bool initialized_ = false;
 public:
  void reset() { initialized_ = false; }
  float update(const Imu& imu, float dt) {
    const float accel = std::atan2(-imu.ax, std::sqrt(imu.ay*imu.ay + imu.az*imu.az)) * 180.0f / 3.14159265f;
    if (!initialized_ || dt <= 0 || dt > .2f) {
      pitch_ = accel;
      initialized_ = true;
    } else {
      const float predicted = wrapDegrees(pitch_ + imu.gy * dt);
      const float alpha = .5f / (.5f + dt);
      pitch_ = wrapDegrees(predicted + (1-alpha)*wrapDegrees(accel-predicted));
    }
    return pitch_;
  }
};

// Hysteresis + heel strike followed by forefoot contact and toe-off.
// Thresholds must be calibrated for the actual FSRs, shoes and participant.
class StepDetector {
  enum Phase { airborne, heelContact, forefootContact } phase_ = airborne;
  uint32_t count_ = 0;
  int64_t strikeMs_ = 0, lastStepMs_ = -1000;
 public:
  uint32_t update(int heel, int ball, int toe, int64_t ms) {
    if (phase_ == airborne && heel > 300 && ms-lastStepMs_ >= 250) {
      phase_ = heelContact; strikeMs_ = ms;
    }
    if (phase_ == heelContact && (ball > 300 || toe > 300)) phase_ = forefootContact;
    if (phase_ != airborne && heel < 150 && ball < 150 && toe < 150) {
      if (phase_ == forefootContact && ms-strikeMs_ >= 100 && ms-strikeMs_ < 3000) {
        ++count_; lastStepMs_ = ms;
      }
      phase_ = airborne;
    }
    if (phase_ != airborne && ms-strikeMs_ > 3000) phase_ = airborne;
    return count_;
  }
};

template<typename T, unsigned Capacity> class Ring {
  T data_[Capacity]; unsigned head_=0, count_=0;
 public:
  unsigned size() const { return count_; }
  bool push(const T& item) {
    if (count_ == Capacity) return false;
    data_[(head_+count_)%Capacity]=item; ++count_; return true;
  }
  const T& at(unsigned index) const { return data_[(head_+index)%Capacity]; }
  void pop(unsigned count) { head_=(head_+count)%Capacity; count_-=count; }
};
