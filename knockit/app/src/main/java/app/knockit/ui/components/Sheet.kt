package app.knockit.ui.components

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.spring
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.gestures.Orientation
import androidx.compose.foundation.gestures.detectTapGestures
import androidx.compose.foundation.gestures.draggable
import androidx.compose.foundation.gestures.rememberDraggableState
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material3.Icon
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.Stable
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import app.knockit.ui.theme.Knockit
import app.knockit.ui.theme.KnockitRadius
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/** Receiver scope for [KnockitSheet] providing staggered child entrance animations. */
@Stable
interface KnockitSheetScope : ColumnScope {
    @Composable
    fun Modifier.sheetStagger(index: Int): Modifier
}

private class KnockitSheetScopeImpl(column: ColumnScope) : KnockitSheetScope, ColumnScope by column {
    @Composable
    override fun Modifier.sheetStagger(index: Int): Modifier {
        val v = remember { Animatable(0f) }
        LaunchedEffect(Unit) {
            delay(50L * index.coerceIn(0, 10))
            v.animateTo(1f, spring(dampingRatio = 0.84f, stiffness = 220f))
        }
        val rise = with(LocalDensity.current) { 12.dp.toPx() }
        return graphicsLayer {
            alpha = v.value
            translationY = (1f - v.value) * rise
        }
    }
}

/**
 * iOS-style draggable modal bottom sheet:
 * - `32.dp` top rounded corners with crisp top specular rim
 * - `36 × 5.dp` grabber pill + `32.dp` frosted close circle (`48.dp` accessible hit area)
 * - Dim scrim fade, spring slide-in/out, drag-to-dismiss with velocity fling
 * - Proper `imePadding()` + `navigationBarsPadding()`
 */
@Composable
fun KnockitSheet(
    visible: Boolean,
    onDismiss: () -> Unit,
    modifier: Modifier = Modifier,
    maxHeightFraction: Float = 0.90f,
    dismissible: Boolean = true,
    content: @Composable KnockitSheetScope.() -> Unit,
) {
    val p = Knockit.colors
    val haptics = rememberKnockitHaptics()
    val density = LocalDensity.current
    val scope = rememberCoroutineScope()
    val dragOffset = remember { Animatable(0f) }
    val dismissPx = with(density) { 120.dp.toPx() }
    val flingPx = with(density) { 950.dp.toPx() }

    LaunchedEffect(visible) {
        if (visible) dragOffset.snapTo(0f)
    }

    val close = {
        haptics.tick()
        onDismiss()
    }

    BoxWithConstraints(modifier.fillMaxSize()) {
        val maxSheetHeight = maxHeight * maxHeightFraction

        // Dim scrim
        AnimatedVisibility(
            visible = visible,
            enter = fadeIn(KnockitMotion.FadeSpec(260)),
            exit = fadeOut(KnockitMotion.FadeSpec(220)),
        ) {
            val scrimSrc = remember { MutableInteractionSource() }
            Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(p.scrim)
                    .then(
                        if (dismissible) {
                            Modifier.clickable(scrimSrc, indication = null, onClick = close)
                        } else {
                            Modifier.pointerInput(Unit) { detectTapGestures { } }
                        },
                    ),
            )
        }

        // Sheet container
        AnimatedVisibility(
            visible = visible,
            modifier = Modifier.align(Alignment.BottomCenter),
            enter = slideInVertically(KnockitMotion.SheetSpring()) { it },
            exit = slideOutVertically(
                spring(dampingRatio = Spring.DampingRatioNoBouncy, stiffness = 420f),
            ) { it },
        ) {
            Column(
                modifier = Modifier
                    .fillMaxWidth()
                    .heightIn(max = maxSheetHeight)
                    .graphicsLayer { translationY = dragOffset.value }
                    .clip(KnockitRadius.SheetShape)
                    .background(p.sheet)
                    .border(
                        width = 1.dp,
                        brush = Brush.verticalGradient(
                            0f to p.glassEdgeHi,
                            0.18f to p.glassEdgeLo,
                            0.5f to Color.Transparent,
                        ),
                        shape = KnockitRadius.SheetShape,
                    )
                    .pointerInput(Unit) { detectTapGestures { } }
                    .imePadding()
                    .navigationBarsPadding(),
            ) {
                if (dismissible) {
                    Box(
                        modifier = Modifier
                            .fillMaxWidth()
                            .height(54.dp)
                            .draggable(
                                state = rememberDraggableState { delta ->
                                    scope.launch {
                                        dragOffset.snapTo((dragOffset.value + delta).coerceAtLeast(0f))
                                    }
                                },
                                orientation = Orientation.Vertical,
                                onDragStopped = { velocity ->
                                    if (dragOffset.value > dismissPx || velocity > flingPx) {
                                        close()
                                    } else {
                                        dragOffset.animateTo(0f, KnockitMotion.LiquidSpring())
                                    }
                                },
                            ),
                    ) {
                        // Grabber pill (36 × 5 dp)
                        Box(
                            modifier = Modifier
                                .align(Alignment.TopCenter)
                                .padding(top = 10.dp)
                                .size(width = 36.dp, height = 5.dp)
                                .clip(KnockitRadius.CapsuleShape)
                                .background(p.inkFaint),
                        )

                        // Frosted close circle (32 dp visual, 48 dp touch target)
                        val closeSrc = remember { MutableInteractionSource() }
                        Box(
                            modifier = Modifier
                                .align(Alignment.CenterEnd)
                                .padding(end = 10.dp, top = 4.dp)
                                .size(48.dp)
                                .pressScale(closeSrc, 0.88f)
                                .clickable(
                                    interactionSource = closeSrc,
                                    indication = null,
                                    role = Role.Button,
                                    onClick = close,
                                )
                                .semantics { contentDescription = "Close" },
                            contentAlignment = Alignment.Center,
                        ) {
                            Box(
                                modifier = Modifier
                                    .size(32.dp)
                                    .glassInner(shape = CircleShape, fill = p.inkFaint),
                                contentAlignment = Alignment.Center,
                            ) {
                                Icon(
                                    imageVector = Icons.Rounded.Close,
                                    contentDescription = null,
                                    tint = p.inkSoft,
                                    modifier = Modifier.size(17.dp),
                                )
                            }
                        }
                    }
                } else {
                    Box(Modifier.height(24.dp))
                }

                Column(
                    modifier = Modifier
                        .fillMaxWidth()
                        .verticalScroll(rememberScrollState())
                        .padding(horizontal = 22.dp)
                        .padding(top = 2.dp, bottom = 28.dp),
                ) {
                    val scopeImpl = remember(this) { KnockitSheetScopeImpl(this) }
                    scopeImpl.content()
                }
            }
        }
    }
}
