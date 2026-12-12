package org.ungoogled.ui;

import android.content.Context;
import android.hardware.display.DisplayManager;
import android.view.Display;

/** Build-time enabled version of ShindouAris' high refresh option. */
public final class RefreshRate {
    private static volatile float maximum;
    private RefreshRate() {}

    public static void install(Context context) {
        DisplayManager manager = context.getSystemService(DisplayManager.class);
        Display display = manager == null ? null : manager.getDisplay(Display.DEFAULT_DISPLAY);
        if (display == null) return;
        float highest = display.getRefreshRate();
        for (Display.Mode mode : display.getSupportedModes()) highest = Math.max(highest, mode.getRefreshRate());
        maximum = highest;
    }

    public static float window(float requested) { return requested == 60f ? 0f : requested; }
    public static long map(long requested) {
        return requested == 0 || requested >= 30 ? Math.max(requested, Math.round(maximum)) : requested;
    }
    public static int map(Object controller, int requested) { return (int) map((long) requested); }
    public static boolean adaptive(boolean enabled) { return false; }
}
