#!/usr/bin/env python3
"""
KameraKita AI — Buyer Delivery & Schema 3.3 Sample Verifier

Verifies one or more exported clip folders before buyer/annotator delivery:
  - Ensures no encrypted (.enc) files remain
  - Validates presence of video.mp4, imu.csv, frame_timestamps.csv, manifest.json
  - Validates imu.csv strictly monotonic timestamps per channel (ACCEL, GYRO)
  - Validates frame_timestamps.csv strictly monotonic PTS
  - Validates manifest.json schema 3.3 blocks: sync, camera (mount + intrinsics), imu, quality
  - Checks privacy & legal compliance: flags face_pii_detected == true (unless pii_blurred == true)
    and flags missing consent when review.json declares other_people == true

Usage:
  python tools/verify_sample.py <clip_dir_or_batch_root>
"""

import csv
import hashlib
import json
import math
import sys
from pathlib import Path


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def check_imu_csv(path: Path) -> tuple[list[str], dict]:
    errors: list[str] = []
    counts = {"ACCEL": 0, "GYRO": 0}
    last_ts: dict[str, int] = {}

    if not path.is_file() or path.stat().st_size == 0:
        return [f"Missing or empty {path.name}"], counts

    with path.open("r", encoding="utf-8", newline="") as f:
        reader = csv.reader(f)
        header = next(reader, None)
        if header != ["timestamp", "sensor", "x", "y", "z"]:
            return [f"Invalid imu.csv header: {header}"], counts

        for line_no, row in enumerate(reader, start=2):
            if len(row) != 5:
                errors.append(f"imu.csv line {line_no}: expected 5 columns, got {len(row)}")
                break
            sensor = row[1]
            if sensor not in counts:
                errors.append(f"imu.csv line {line_no}: unknown sensor '{sensor}'")
                break
            try:
                ts = int(row[0])
                vals = [float(row[2]), float(row[3]), float(row[4])]
            except ValueError:
                errors.append(f"imu.csv line {line_no}: non-numeric value")
                break
            if any(not math.isfinite(v) for v in vals):
                errors.append(f"imu.csv line {line_no}: non-finite float")
                break
            if sensor in last_ts and ts <= last_ts[sensor]:
                errors.append(f"imu.csv line {line_no}: non-monotonic timestamp for {sensor} ({ts} <= {last_ts[sensor]})")
                break
            last_ts[sensor] = ts
            counts[sensor] += 1

    if counts["ACCEL"] == 0 or counts["GYRO"] == 0:
        errors.append(f"imu.csv incomplete channels: ACCEL={counts['ACCEL']}, GYRO={counts['GYRO']}")

    return errors, counts


def check_frame_timestamps_csv(path: Path) -> tuple[list[str], int]:
    errors: list[str] = []
    if not path.is_file() or path.stat().st_size == 0:
        return [f"Missing or empty {path.name}"], 0

    count = 0
    last_pts = -1
    with path.open("r", encoding="utf-8", newline="") as f:
        reader = csv.reader(f)
        header = next(reader, None)
        if header != ["frame_index", "pts_ns"]:
            return [f"Invalid frame_timestamps.csv header: {header}"], 0
        for line_no, row in enumerate(reader, start=2):
            if len(row) != 2:
                errors.append(f"frame_timestamps.csv line {line_no}: expected 2 columns")
                break
            try:
                _ = int(row[0])
                pts = int(row[1])
            except ValueError:
                errors.append(f"frame_timestamps.csv line {line_no}: non-integer value")
                break
            if pts <= last_pts:
                errors.append(f"frame_timestamps.csv line {line_no}: non-monotonic pts_ns ({pts} <= {last_pts})")
                break
            last_pts = pts
            count += 1

    if count == 0:
        errors.append("frame_timestamps.csv has 0 frames")
    return errors, count


def verify_clip_dir(clip_dir: Path) -> bool:
    errors: list[str] = []
    warnings: list[str] = []

    enc_files = list(clip_dir.rglob("*.enc"))
    if enc_files:
        errors.append(f"Encrypted files present (must be decrypted for buyer): {[p.name for p in enc_files]}")

    video = clip_dir / "video.mp4"
    if not video.is_file():
        mp4s = sorted(p for p in clip_dir.glob("*.mp4") if p.is_file() and not p.name.endswith("_narrated.mp4"))
        if mp4s:
            video = mp4s[0]
    if not video.is_file() or video.stat().st_size == 0:
        errors.append("Missing or empty video MP4")

    imu_errs, imu_counts = check_imu_csv(clip_dir / "imu.csv")
    errors.extend(imu_errs)

    ts_errs, frame_count = check_frame_timestamps_csv(clip_dir / "frame_timestamps.csv")
    errors.extend(ts_errs)

    manifest_path = clip_dir / "manifest.json"
    if not manifest_path.is_file():
        errors.append("Missing manifest.json")
        manifest = {}
    else:
        try:
            manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        except Exception as exc:
            errors.append(f"Invalid manifest.json: {exc}")
            manifest = {}

    if manifest:
        for block in ("sync", "camera", "imu", "quality"):
            if not isinstance(manifest.get(block), dict):
                errors.append(f"manifest.json missing '{block}' block")

        integrity = manifest.get("integrity", {})
        if isinstance(integrity, dict):
            expected_video_sha = integrity.get("video_sha256")
            if isinstance(expected_video_sha, str) and len(expected_video_sha) == 64 and video.is_file():
                actual_video_sha = sha256_file(video)
                if actual_video_sha.lower() != expected_video_sha.lower():
                    errors.append(
                        f"SHA-256 MISMATCH: video.mp4={actual_video_sha} != manifest={expected_video_sha}"
                    )
            else:
                errors.append("manifest.json missing valid integrity.video_sha256")
            if not integrity.get("signature"):
                errors.append("manifest.json missing integrity.signature")
            if not integrity.get("manifest_sha256"):
                errors.append("manifest.json missing integrity.manifest_sha256")
            if not integrity.get("signature_algorithm"):
                errors.append("manifest.json missing integrity.signature_algorithm")
        else:
            errors.append("manifest.json missing 'integrity' block")

        cam = manifest.get("camera", {})
        if isinstance(cam, dict):
            if not cam.get("mount"):
                errors.append("manifest.json camera.mount missing")
            if cam.get("fx") is None and cam.get("hfov_deg") is None:
                warnings.append("manifest.json camera intrinsics (fx/hfov_deg) missing")

        qual = manifest.get("quality", {})
        if isinstance(qual, dict):
            hand_ratio = qual.get("hand_in_frame_ratio")
            if isinstance(hand_ratio, (int, float)) and hand_ratio < 0.30:
                warnings.append(f"Low hand_in_frame_ratio: {hand_ratio:.2f} (< 0.30)")
            if qual.get("face_pii_detected") is True and qual.get("pii_blurred") is not True:
                errors.append(
                    f"PRIVACY BLOCK: face_pii_detected=true ({qual.get('face_frames_detected', 0)} frames) "
                    "without pii_blurred=true — blur faces before buyer delivery!"
                )

    review_path = clip_dir / "review.json"
    if review_path.is_file():
        try:
            review = json.loads(review_path.read_text(encoding="utf-8"))
            if review.get("other_people") is True:
                consent_dir = clip_dir / "consent"
                consents = [p for p in consent_dir.iterdir() if p.is_file()] if consent_dir.is_dir() else []
                if not consents:
                    errors.append("LEGAL BLOCK: review.json has other_people=true but consent/ is empty")
        except Exception as exc:
            warnings.append(f"Could not parse review.json: {exc}")

    status = "PASS" if not errors else "FAIL"
    print(f"[{status}] {clip_dir.name} | IMU ACCEL={imu_counts['ACCEL']} GYRO={imu_counts['GYRO']} | frames={frame_count}")
    for w in warnings:
        print(f"  WARN: {w}")
    for e in errors:
        print(f"  ERROR: {e}")
    return not errors


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: python tools/verify_sample.py <clip_dir_or_batch_root>")
        return 2

    target = Path(sys.argv[1]).resolve()
    if not target.is_dir():
        print(f"Not a directory: {target}")
        return 2

    if (target / "manifest.json").is_file() or (target / "video.mp4").is_file():
        clip_dirs = [target]
    else:
        clip_dirs = sorted(
            p for p in target.iterdir()
            if p.is_dir() and ((p / "manifest.json").is_file() or (p / "video.mp4").is_file())
        )

    if not clip_dirs:
        print(f"No clip folders found in {target}")
        return 1

    passed = sum(1 for d in clip_dirs if verify_clip_dir(d))
    print(f"\nSummary: {passed}/{len(clip_dirs)} clips passed buyer verification.")
    return 0 if passed == len(clip_dirs) else 1


if __name__ == "__main__":
    raise SystemExit(main())
