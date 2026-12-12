package org.ungoogled.patches.shared

import app.morphe.patcher.patch.ApkFileType
import app.morphe.patcher.patch.AppTarget
import app.morphe.patcher.patch.Compatibility

internal object Constants {
    val COMPATIBILITY_MAPS = Compatibility(
        name = "Google Maps", packageName = "com.google.android.apps.maps",
        apkFileType = ApkFileType.APK_REQUIRED, appIconColor = 0x4285F4,
        signatures = setOf("f0fd6c5b410f25cb25c3b53346c8972fae30f8ee7411df910480ad6b2d60db83",
            "7ce83c1b71f3d572fed04c8d40c5cb10ff75e6d87d9df6fbd53f0468c2905053"),
        targets = listOf(AppTarget("26.49.00.1032234246", 1068916962, false, 32),
            AppTarget("26.50.00.1037654286", 1068929003, false, 32)),
    )
}
