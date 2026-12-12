package org.ungoogled.patches.maps.ui

import app.morphe.patcher.patch.bytecodePatch
import app.morphe.patcher.resource.ResourceType
import java.util.Properties

// The ShindouAris bytecode hooks call mapsId() while resolving their targets.
private object InputResources
private val entries by lazy {
    Properties().apply {
        requireNotNull(InputResources::class.java.getResourceAsStream("/maps-input.properties")).use { load(it) }
    }
}
internal fun inputResource(key: String) = requireNotNull(entries.getProperty(key)) { "Missing $key in stock APK" }
internal fun mapsId(type: ResourceType, name: String) = Integer.decode(inputResource("${type.value}/$name"))

internal val sharedExtensionPatch = bytecodePatch {
    extendWith("extensions/overlay.mpe")
}
