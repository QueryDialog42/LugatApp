package com.gencoproducts.lugatapp

import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import org.json.JSONObject
import java.io.File

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        when (savedThemeMode()) {
            "light" -> window.setBackgroundDrawableResource(R.drawable.launch_background_light)
            "dark" -> window.setBackgroundDrawableResource(R.drawable.launch_background_dark)
        }
    }

    override fun popSystemNavigator(): Boolean {
        moveTaskToBack(true)
        return true
    }

    private fun savedThemeMode(): String? =
        try {
            JSONObject(File(filesDir, "settings.json").readText()).optString("themeMode")
        } catch (e: Exception) {
            null
        }
}
