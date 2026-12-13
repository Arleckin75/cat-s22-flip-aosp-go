# Offline phone checks

Small Apache-2.0 development app, installed separately from the ROM. No
Internet permission, account, map service, third-party SDK or downloaded
dependency. It is not included in the product and does not change HALs or
system settings. The debug signing key belongs only to this tool.

Build using an existing JDK and Android SDK (platform/build-tools 36):

```powershell
python repo/tools/field-check/build.py --out artifacts/field-check
```

The output directory must be outside the repository: it holds the APK and
the private development signing key. Do not publish the key or recorded locations.

The Russian UI has two tabs:

- GPS: start/stop a real GPS-provider session, satellites/used satellites,
  strongest CN0, coordinates, accuracy, elapsed time to first position,
  update age and approximate accumulated distance (including GPS drift).
  Mock locations are ignored. A location foreground service and partial
  wake lock keep recording without USB and with the screen off. The ongoing
  notification also has a stop action. The service stops after 30 minutes,
  is not restarted automatically and does not start on boot.
- Sensors: select an available continuous/on-change sensor and see its
  values and event count. Samples are logged only while this screen is
  active; screen timeout is inhibited on this tab. One-shot/special-trigger
  sensors are excluded. Enumeration alone does not establish hardware health.
  The selected sensor is remembered across tab changes and activity recreation;
  light and proximity have distinct labels despite sharing a hardware name.

Grant precise location and notification permissions before starting GPS.
Android may require notification delivery to be enabled separately if the
user has disabled it. All records are UTF-8 JSON Lines flushed per record:

```text
/sdcard/Android/data/cats22.fieldcheck/files/sessions/
```

Retrieve after reconnecting with the project's pinned device:

```powershell
tools/platform-tools/adb.exe -s S226000921026613 pull /sdcard/Android/data/cats22.fieldcheck/files/sessions artifacts/field-check/phone-sessions
```

GPS records include wall-clock and monotonic times; use monotonic times for
durations, because the phone RTC may be wrong. Satellite records contain
SVID, constellation, CN0, azimuth, elevation and used-in-fix status. Position
records contain accuracy and available speed/altitude/bearing values.
Sensors use Android's monotonic event timestamp and record their type and
vendor. Logs survive stopping/reopening the app; uninstalling it removes
its app-specific logs. A killed process may leave a file without a stop event.
Heartbeat records every five seconds include screen and charging-connection
state, so a no-fix run still proves that the recorder stayed active. Step
counter/detector access also requires the activity-recognition permission.

Validation must distinguish installation/UI and callback delivery from a
real outdoor position fix. A no-fix result indoors is not an outdoor failure.

## Stationary sensor subscriptions

The included development instrumentation subscribes to every enumerated sensor
without asking the owner to move a phone attached to a short USB cable:

```powershell
tools/platform-tools/adb.exe -s S226000921026613 shell am instrument -w -r cats22.fieldcheck/.SensorProbe
```

It uses a foreground activity, collects real events for a bounded 12-second
sample, streams progress every two seconds, then unregisters listeners and
cancels one-shot triggers. It does not simulate motion or change system settings.
Run only when the GPS recorder is stopped: instrumentation restarts this app.
Each invocation replaces its own `stationary-probe/result.json` and
`events.jsonl` files; archive them before another run if needed. Other sessions
are preserved. Results live under the app's external files directory.

`accepted=true` proves subscription acceptance. `events_received` proves
callback delivery. `subscribed_no_event` does not mean a broken step/gesture
sensor on a stationary phone. Physical responses and calibration require
separate observation; this probe does not claim them.
