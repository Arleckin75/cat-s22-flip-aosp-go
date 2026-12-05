CAT S22 Flip (s22a64): no ConfigStore HAL.

Android 16 has no android.hardware.configstore entry in its framework
compatibility matrix, so the service cannot register and init restarts it
every few seconds. SurfaceFlinger reads its settings from ro.surface_flinger.*
properties instead. This file stands in for the service.
