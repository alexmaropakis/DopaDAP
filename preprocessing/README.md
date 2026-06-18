# PraxisDAP — Lever ICSS Preprocessing & Synchronization

MATLAB pipeline for preprocessing and synchronizing Plexon-recorded lever-press ICSS
sessions with Bonsai camera recordings. It concatenates raw `.mat` files, binarizes
analog channels, aligns NIDAQ with up to two cameras via a shared sync pulse, optionally
trims to the behavioral window, and writes a standard set of output files for downstream
analysis.

NIDAQ (Plexon) is the single source of truth: it serves as both the reference clock and
the behavior clock. Every camera is aligned to it.

## Pipeline at a glance

```
loadSessions_lever                      orchestrator (knows the lever wiring)
  ├── concatRawMat                      stitch session .mat files end-to-end
  ├── binarizeChannels                  Schmitt / midpoint / none per channel
  ├── readCameraSync                    read Bonsai CSV sync (by header), fill skips
  ├── syncSystems                       ISI → z-score → xcorr → assignTimeStamp
  │     └── assignTimeStamp             canonical pulse-anchored timestamp fill
  └── trimToEvent                       post-sync, common-time crop (toggleable)

checkFrameAlignment                     diagnostic: is the counter a counter?
```

Only `loadSessions_lever` knows the lever channel assignments. Every other function takes
channel assignments as inputs, so a future `loadSessions_licking` can reuse all of them
with different options.

## Requirements

- MATLAB (developed against R2021b+ for the `arguments` block and string handling)
- All eight `.m` files on the MATLAB path
- `ffmpeg` only if you later add video trimming (not required by the core pipeline)

## Quick start

```matlab
% One session, both cameras, default lever config
loadSessions_lever("D:\Recordings\20250101-mouse1_lever");

% Before a batch, confirm the frame counter and CSV/video frame counts
info = checkFrameAlignment("…\times_cam1_….csv", "…\cam1_….avi");

% NIDAQ only, no trimming
loadSessions_lever(sessionpath, cameras="none", trimFrames=false);

% One camera, custom event cap
loadSessions_lever(sessionpath, cameras="cam1", maxTrials=300);
```

## Channel configuration

Channel assignment and binarization are passed as parallel options, with the lever rig as
the defaults. To reassign a channel or change how it is binarized, edit the call or the
defaults in `loadSessions_lever` — the processing helpers never hardcode names.

| option         | default                                                   |
|----------------|-----------------------------------------------------------|
| `channels`     | `["AI01","AI02","AI06","AI07","AI08"]`                    |
| `channelNames` | `["Laser","LED","IR_Sensor","Lever","Sync_Pulse"]`        |
| `methods`      | `["schmitt","none","midpoint","schmitt","midpoint"]`      |
| `thresholds`   | `[-200 -800; NaN NaN; NaN NaN; 3000 300; NaN NaN]`        |
| `eventChannel` | `"Lever"`  (its onsets drive cap/trim)                    |
| `syncChannel`  | `"Sync_Pulse"`  (cross-system alignment)                  |

Binarization methods:

- `schmitt` — hysteresis threshold using the channel's `[high low]` row. State goes high
  at `high`, low at `low`, holding between, so edge noise produces no spurious flips.
- `midpoint` — scale-independent threshold halfway between the 5th and 95th percentile,
  for a clean digital line of unknown voltage range.
- `none` — channel kept analog, omitted from the binarized table.

### Filling a threshold

`IR_Sensor` and `LED` default to `midpoint` / `none` because their thresholds are not yet
measured. When you measure them, change the channel's `methods` entry to `"schmitt"` and
put the numbers in the matching `thresholds` row. A `schmitt` channel left at `NaN NaN`
raises a clear error rather than producing garbage, so an unfilled threshold is loud.

## Camera handling

- `cameras` = `"none" | "cam1" | "cam2" | "both"` (default `"both"`), intersected with what
  is actually found. Request both but only `cam1` is present → it processes `cam1` and warns.
- Cameras are detected by pairing `times_cam<N>_*.csv` with `cam<N>_*.avi`.
- The Bonsai sync line is read by header name (`syncHeader`, default `"Item3"`), so column
  position cannot break it.

### Skipped frames

`readCameraSync` detects gaps in the frame-counter column (`frameCounterHeader`, default
`"Item4"`) and fills them by repeating the previous row, renumbering the counter, and
flagging the inserted rows. It re-checks and reports any remaining gaps, and refuses to
fill if more than 1000 gaps are found (a sign of a broken file).

Filling requires a real frame counter. Run `checkFrameAlignment` first to confirm `Item4`
is a monotonic integer index and not a timestamp:

- If it reports **"looks like a frame counter"** and a zero CSV-video mismatch → the fill
  works as intended.
- If it warns that `Item4` **looks like a timestamp** → move it from `frameCounterHeader`
  to `timeHeader`; the fill stays dormant (correct — you cannot fill against a timestamp),
  and frame rate is computed from the timestamps instead.

Note: alignment in `syncSystems` is by sync-pulse *timestamp*, not by frame index, so a
dropped frame is tolerated structurally even without filling. Filling matters mainly for
downstream pose estimation (DeepLabCut / SLEAP), where CSV row N must correspond to video
frame N.

## Synchronization

Following the Sabatini pipeline method:

1. Extract sync rising edges per system.
2. Compute inter-pulse intervals (ISI) and z-score them.
3. Cross-correlate each camera's ISI sequence against NIDAQ's to recover the lag and the
   first common pulse.
4. Assign every sample a common timestamp via `assignTimeStamp` (pin each rising edge to
   the reference time, linearly fill between pulses, extrapolate after the last).
5. Choose the common start as the latest onset across NIDAQ and all cameras.

Set `plotSync=true` (default) to save `Summary_syncing_timestamp.png`. The residual-at-
pulses panel should sit near zero for each camera; check this on one session before
trusting a batch.

## Trimming

`trimToEvent` runs **after** sync, in common time, so NIDAQ and both cameras are cropped by
the same time window and stay registered.

- `trimFrames` (default `true`) — master toggle. When `false`, nothing is cropped.
- `maxTrials` (default 400) — event cap; the session is capped before the window is taken.
- `padSeconds` (default 10) — padding before the first and after the last event.

The window is `[t(first_event) - padSeconds, t(last_event) + padSeconds]`, with events read
from `eventChannel`.

### Video is not cut — the frame window is recorded instead

The behavioral data and the camera CSV/time vectors are trimmed, but the `.avi` is **never
cut**. Given 1:1 CSV-to-video frame correspondence, cutting buys only disk space and risks
an off-by-N frame offset; the common-time map already lets you pull the behavioral-window
frames from the full video at analysis time. So instead of cutting, the pipeline records the
true video-frame window in `params.sync.frameWindow.<cam>` = `[firstFrame lastFrame]`, taken
from the frame counter (not table rows, so synthetic filled rows do not shift it).

Pull the window's frames from the untrimmed video at analysis time:

```matlab
fw = params.sync.frameWindow.cam1;          % [firstFrame lastFrame]
v = VideoReader(aviPath);
v.CurrentTime = (fw(1)-1) / params.sync.camFs.cam1;
% read frames fw(1)..fw(2) as needed
```

If you ever need a physical clip (collaborator, storage), `extractVideoClip` cuts a
frame-accurate clip from the frame window. It is standalone and optional, not part of the
main path:

```matlab
extractVideoClip(aviPath, params.sync.frameWindow.cam1);
```

## Outputs

Written to `outputPath` (default the session folder), named by `outputName` (default the
session folder name):

| file                          | contents                                              |
|-------------------------------|-------------------------------------------------------|
| `sync_<name>.mat`             | `params` (with `params.sync.*`), `session`            |
| `timeseries_<name>.mat`       | `timeSeries` struct array (DataJoint-compatible)      |
| `data_<name>.mat`             | `raw`, `bin`, `t`, `Fs`, and `camera_cam<N>` structs  |
| `behavior_<name>.mat`         | `session`, `sessionName`                              |
| `<name>_processed.mat`        | `raw`, `bin`, `Fs`, `t` (conventional per-session)    |

Key `params.sync` fields: `timeNI`, `timeCamera.<cam>`, `commonStartNI`,
`commonStartCamera.<cam>`, `behaviorOffset.NI` (0), `behaviorOffset.Camera.<cam>`,
`behaviorFs`, `camFs.<cam>`, `frameWindow.<cam>` (`[firstFrame lastFrame]` into the
untrimmed video), `trimWindow`, `trimmed`.

`timeSeries` entries keep each signal at its native rate (no resampling); `commonTime`
bridges systems. Fields: `name`, `system` (`NI`/`Cam`), `finalFs`, `demux_freq` (empty —
photometry only), `behavior_offset`, `commonTime`, `data`.

To locate a NIDAQ event in a camera, find the nearest `commonTime`:

```matlab
[~, frameIdx] = min(abs(params.sync.timeCamera.cam1 - eventTimeNI));
```

## Files

| file                   | role                                                       |
|------------------------|------------------------------------------------------------|
| `loadSessions_lever.m` | orchestrator; owns lever defaults and output contract      |
| `concatRawMat.m`       | concatenate raw `.mat` channels across a session           |
| `binarizeChannels.m`   | per-channel Schmitt / midpoint / none binarization         |
| `readCameraSync.m`     | read Bonsai CSV sync by header; fill skipped frames         |
| `syncSystems.m`        | NIDAQ-baseline ISI-xcorr sync over up to two cameras        |
| `assignTimeStamp.m`    | canonical pulse-anchored timestamp fill (Sabatini)         |
| `trimToEvent.m`        | post-sync common-time crop with cap and padding            |
| `extractVideoClip.m`   | optional standalone frame-accurate clip extractor          |
| `checkFrameAlignment.m`| diagnostic for the frame counter and CSV/video counts      |

## Assumptions to verify against real data

- **Multiple `.mat` per session are temporal continuations**, concatenated end-to-end in
  filename order. If they are independent recordings, the discovery loop needs changing.
- **`Item3` is sync, `Item4` is the frame counter.** Confirm with `checkFrameAlignment`.
- **Two-camera `timeCamera` shape.** The original pipeline assumed one camera; this stores
  `params.sync.timeCamera.cam1` / `.cam2`. If the DataJoint loader expects a single
  `timeCamera`, that field shape needs reconciling.
- **`IR_Sensor` / `LED` thresholds** are not yet set; fill them in `thresholds` when known.

## Roadmap

- `loadSessions_licking` reusing these helpers with the lateralized-licking channel map.
- Markerless pose estimation (DeepLabCut / SLEAP), with Anipose for 3D from the two camera
  views, feeding reach kinematics back into the existing reach-to-press metrics. Pose runs
  on the full video using `params.sync.frameWindow` to index the behavioral window.
