package app.knockit.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import app.knockit.ui.theme.Knockit

val KnockitHeaderHeight: Dp = 104.dp

/** Visual semantics for the compact animated live status pill under the wordmark. */
enum class HeaderStatusKind {
    LIVE,
    CONNECTING,
    RECONNECTING,
    OFFLINE,
    PREVIEW,
}

/**
 * Floating centered heavy **`PinWhere`** wordmark header (`36.sp`, Black weight, `-0.025.em` tracking)
 * layered over a progressive frosted gradient backdrop, with an optional compact animated status pill
 * and trailing circular glass action button.
 */
@Composable
fun KnockitHeader(
    modifier: Modifier = Modifier,
    title: String = "PinWhere",
    statusText: String? = null,
    statusKind: HeaderStatusKind = HeaderStatusKind.LIVE,
    scrolled: Boolean = false,
    onStatusClick: (() -> Unit)? = null,
    trailingIcon: ImageVector? = null,
    trailingContentDescription: String? = null,
    onTrailingClick: (() -> Unit)? = null,
) {
    val p = Knockit.colors
    val dotColor = when (statusKind) {
        HeaderStatusKind.LIVE -> p.good
        HeaderStatusKind.CONNECTING, HeaderStatusKind.RECONNECTING -> p.warn
        HeaderStatusKind.OFFLINE -> p.bad
        HeaderStatusKind.PREVIEW -> p.inkSoft
    }
    val pulsing = statusKind == HeaderStatusKind.LIVE ||
        statusKind == HeaderStatusKind.CONNECTING ||
        statusKind == HeaderStatusKind.RECONNECTING

    Box(modifier.fillMaxWidth()) {
        TopProgressiveScrim(
            height = if (statusText != null) 128.dp else 92.dp,
            scrolled = scrolled,
        )

        Box(
            modifier = Modifier
                .fillMaxWidth()
                .statusBarsPadding()
                .padding(horizontal = 12.dp, vertical = 6.dp),
        ) {
            Column(
                modifier = Modifier
                    .align(Alignment.Center)
                    .padding(horizontal = 52.dp),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                Text(
                    text = title,
                    style = Knockit.type.wordmark,
                    color = p.ink,
                    maxLines = 1,
                )
                AnimatedVisibility(
                    visible = statusText != null,
                    enter = fadeIn(KnockitMotion.FadeSpec(220)),
                    exit = fadeOut(KnockitMotion.FadeSpec(180)),
                ) {
                    Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        Spacer(Modifier.height(6.dp))
                        StatusPill(
                            label = statusText.orEmpty(),
                            color = dotColor,
                            pulsing = pulsing,
                            onClick = onStatusClick,
                            modifier = if (statusKind == HeaderStatusKind.CONNECTING || statusKind == HeaderStatusKind.RECONNECTING) {
                                Modifier.shimmerGlow(tint = dotColor.copy(alpha = 0.2f))
                            } else {
                                Modifier
                            },
                        )
                    }
                }
            }

            if (trailingIcon != null && onTrailingClick != null) {
                GlassIconCircle(
                    icon = trailingIcon,
                    contentDescription = trailingContentDescription ?: "Action",
                    onClick = onTrailingClick,
                    modifier = Modifier.align(Alignment.TopEnd).padding(top = 2.dp),
                )
            }
        }
    }
}
