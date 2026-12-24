# KameraKita AI — Egocentric Skilled-Trade Physical-AI Dataset Datasheet

## 1. Overview
- **Dataset Name:** KameraKita AI Skilled-Trade Egocentric Video + Synchronized IMU Dataset
- **Schema Version:** `3.3`
- **Capture Platforms:** iOS (`AVFoundation` + `CoreMotion`) and Android (`CameraX` + `SensorManager`) with unified manifest & timestamp schema
- **Perspective & Mount:** First-person egocentric (`head_mount`), landscape orientation, optical/electronic stabilization disabled for rigid-body IMU alignment

## 2. Directory Layout (Per Clip, Unencrypted Buyer Delivery)
Each delivered clip folder contains clean, unencrypted files (no `.enc` files):
```text
<clip_uuid>/
├── video.mp4               # 1080p (1920x1080), 30 FPS constant, H.264 + AAC audio
├── imu.csv                 # Strictly monotonic 100 Hz ACCEL (m/s^2) & GYRO (rad/s)
├── frame_timestamps.csv    # Per-frame PTS (frame_index,pts_ns) on same clock domain as imu.csv
├── manifest.json           # Unified schema 3.3 telemetry (sync, camera, imu, quality)
├── metadata.json           # Task category, country, workplace_type, device, duration, fps
├── inspection.json         # Container/resolution/FPS/duration technical checks
├── review.json             # Contributor QC checklist & other_people declaration
├── consent/                # Optional signed participant consent documents (PDF/JPG/PNG)
└── DATASET_DATASHEET.md    # This datasheet
```

## 3. Time Synchronization (`sync` & `frame_timestamps.csv`)
- **Single Monotonic Clock Domain:**
  - **iOS:** `mach_absolute_time` (nanoseconds) shared between `CMMotionManager` (`imu.csv`) and `CMSampleBufferGetPresentationTimeStamp` (`frame_timestamps.csv`).
  - **Android:** `elapsed_realtime_nanos` shared between `SensorEvent.timestamp` (`imu.csv`) and `ImageProxy.imageInfo.timestamp` (`frame_timestamps.csv`).
- **`manifest.json` → `sync`:**
  - `clock_source`: `"mach_absolute_time"` or `"elapsed_realtime_nanos"`
  - `video_first_pts_ns`, `video_last_pts_ns`, `imu_first_ns`, `imu_last_ns`
  - `start_offset_ms`: `(video_first_pts_ns - imu_first_ns) / 1e6`
  - `video_frames_logged`: number of logged rows in `frame_timestamps.csv`

## 4. Camera Intrinsics & Mount (`camera`)
- `mount`: `"head_mount"` (or `"chest_mount"`, `"handheld"`, `"tripod"`)
- `lens`: `"ultra_wide_0.5x"` or `"wide_1x"`
- `width`, `height`: pixel dimensions (`1920`, `1080`)
- `fx`, `fy`, `cx`, `cy`: focal lengths & principal point in pixels
  - iOS: captured from `kCMSampleBufferAttachmentKey_CameraIntrinsicMatrix` (`avfoundation_matrix`), with `videoFieldOfView` fallback (`avfoundation_fov_fallback`).
  - Android: captured from `LENS_INTRINSIC_CALIBRATION` (`camera2_intrinsic_calibration`), with focal/sensor fallback (`camera2_focal_fallback`).
- `hfov_deg`: horizontal field of view in degrees

## 5. IMU Specification (`imu.csv` & `imu`)
- **Format:** `timestamp,sensor,x,y,z`
  - `ACCEL`: linear acceleration in `m/s²`
  - `GYRO`: angular velocity in `rad/s`
- **Monotonicity:** strictly increasing `timestamp` per sensor channel, finite numeric values only.
- **`manifest.json` → `imu`:** `accel_samples`, `gyro_samples`, `actual_mean_rate_hz`, `jitter_stddev_ns`.

## 6. Automated Quality & Privacy Signals (`quality`)
- **Hand Presence (~4 FPS):** `hand_frames_analyzed`, `hand_frames_detected`, `hand_in_frame_ratio` (recommended QC threshold `>= 0.30`).
- **Sharpness / Blur (~1 FPS):** Laplacian variance (`blur_score_mean`, `blur_score_min`, `blurry_frame_ratio` where blurry `< 40.0`).
- **Face PII (~1 FPS):** `face_frames_analyzed`, `face_frames_detected`, `face_frame_ratio`, `face_pii_detected`, and `face_timestamps_ms` (timestamps in ms from video start for targeted anonymization).

## 7. Legal, Consent & Privacy Compliance
- All contributors are 18+ and accept KameraKita Terms, Privacy Policy, and Data Contribution Consent prior to recording.
- Clips where other individuals appear include signed release documents in `consent/`.
- Any clip flagged with `quality.face_pii_detected: true` MUST undergo face blurring before delivery to external annotators or dataset buyers.

## 8. Buyer Verification
Run the bundled verification script on any single clip directory or root export folder:
```bash
python tools/verify_sample.py path/to/clip_folder
```
