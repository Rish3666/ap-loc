package app.knockit

import android.graphics.Color
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import app.knockit.ui.KnockitRoot

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // System splash is a blank color canvas; the animated PinWhere splash overlay takes over on frame 1.
        installSplashScreen().setOnExitAnimationListener { it.remove() }

        applySystemBars(isDark = null)
        super.onCreate(savedInstanceState)

        setContent {
            KnockitRoot(
                onDarkThemeChanged = { isDark ->
                    applySystemBars(isDark = isDark)
                },
            )
        }
    }

    private fun applySystemBars(isDark: Boolean?) {
        val style = when (isDark) {
            true -> SystemBarStyle.dark(Color.TRANSPARENT)
            false -> SystemBarStyle.light(Color.TRANSPARENT, Color.TRANSPARENT)
            null -> SystemBarStyle.auto(Color.TRANSPARENT, Color.TRANSPARENT)
        }
        enableEdgeToEdge(
            statusBarStyle = style,
            navigationBarStyle = style,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isNavigationBarContrastEnforced = false
        }
    }
}
