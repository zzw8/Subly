package com.cardnest.cardnest

import android.animation.ValueAnimator
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.provider.Settings
import android.text.TextUtils
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.view.WindowManager
import android.view.WindowManager.LayoutParams
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.HorizontalScrollView
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import kotlin.math.roundToInt

object DynamicIslandOverlayController {
    private var active: Capsule? = null

    fun show(context: Context, apps: List<DueAppEntry>, total: String) {
        dismiss(context)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
            !Settings.canDrawOverlays(context) || apps.isEmpty()) return
        // Both the activity channel and the alarm receiver run on the main thread.
        runCatching {
            val capsule = Capsule(context.applicationContext, apps, total)
            capsule.attach()
            active = capsule
        }
    }

    fun dismiss(context: Context) {
        active?.remove(context.applicationContext)
        active = null
    }

    private class Capsule(
        val context: Context,
        val apps: List<DueAppEntry>,
        val total: String
    ) {
        private val manager = context.getSystemService(WindowManager::class.java)
        private val metrics = context.resources.displayMetrics
        private fun dp(n: Int) = (metrics.density * n).roundToInt()
        private val width = minOf(dp(320), metrics.widthPixels - dp(20))
        private val root = FrameLayout(context)
        private val surface = FrameLayout(context).apply {
            elevation = dp(5).toFloat()
            clipToOutline = true
        }
        private var expanded = false
        private var animator: ValueAnimator? = null

        private val window = LayoutParams(
            WRAP_CONTENT, WRAP_CONTENT, LayoutParams.TYPE_APPLICATION_OVERLAY,
            LayoutParams.FLAG_NOT_FOCUSABLE or LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                LayoutParams.FLAG_LAYOUT_NO_LIMITS or LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH,
            PixelFormat.TRANSLUCENT
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) setFitInsetsTypes(0)
        }

        fun attach() {
            root.setPadding(dp(6), dp(3), dp(6), dp(7))
            root.addView(surface)
            root.setOnTouchListener { _, event ->
                if (expanded && event.actionMasked == MotionEvent.ACTION_OUTSIDE) {
                    render(false)
                    true
                } else false
            }
            render(false)
            manager.addView(root, window)
        }

        fun remove(app: Context) {
            animator?.cancel()
            runCatching { app.getSystemService(WindowManager::class.java).removeViewImmediate(root) }
        }

        private fun label(value: String, size: Int) = TextView(context).apply {
            text = value
            textSize = size.toFloat()
            setTextColor(Color.WHITE)
            setTypeface(Typeface.DEFAULT, Typeface.BOLD)
            gravity = Gravity.CENTER_VERTICAL
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }

        private fun icon(app: DueAppEntry, size: Int) = ImageView(context).apply {
            contentDescription = app.name
            setImageBitmap(LiveIslandNotificationHelper.loadOrFallbackIcon(context, app, dp(size)))
        }

        private fun row() = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }

        private fun pill(): View {
            val size = when (apps.size) {
                in 1..4 -> 22
                in 5..7 -> 18
                in 8..10 -> 15
                else -> 13
            }
            val icons = row()
            apps.forEach { app ->
                icons.addView(icon(app, size), LinearLayout.LayoutParams(dp(size), dp(size)).apply {
                    marginEnd = dp(3)
                })
            }
            icons.setOnClickListener { render(true) }
            val amount = label(total, 14).apply {
                maxWidth = width / 2
                setPadding(dp(5), 0, 0, 0)
                measure(0, 0)
            }
            val strip = HorizontalScrollView(context).apply {
                isHorizontalScrollBarEnabled = false
                addView(icons)
            }
            return row().apply {
                setPadding(dp(10), 0, dp(12), 0)
                minimumHeight = dp(36)
                val available = width - amount.measuredWidth - dp(22)
                addView(strip, minOf((dp(size) + dp(3)) * apps.size, available), WRAP_CONTENT)
                addView(amount)
                setOnClickListener { render(true) }
            }
        }

        private fun action(text: String, color: Int, click: () -> Unit) =
            label(text, 14).apply {
                gravity = Gravity.CENTER
                setTextColor(color)
                layoutParams = LinearLayout.LayoutParams(0, dp(42), 1f)
                background = GradientDrawable().apply {
                    setColor(0x16FFFFFF)
                    cornerRadius = dp(15).toFloat()
                }
                setOnClickListener { click() }
            }

        private fun card(): View {
            val list = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
            apps.forEach { app ->
                list.addView(row().apply {
                    addView(icon(app, 28))
                    addView(label(app.name, 14).apply { setPadding(dp(10), 0, dp(6), 0) },
                        LinearLayout.LayoutParams(0, WRAP_CONTENT, 1f))
                    addView(label(app.priceText, 14).apply { maxWidth = width / 2 })
                }, -1, dp(44))
            }
            val actions = row().apply {
                addView(action("打开订记", 0xFFA9D6FF.toInt()) {
                    render(false)
                    context.startActivity(Intent(context, MainActivity::class.java).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                    })
                })
                addView(View(context), dp(6), 1)
                addView(action("收起", Color.WHITE) { render(false) })
                addView(View(context), dp(6), 1)
                addView(action("关闭", 0xFFFFABA6.toInt()) {
                    LiveIslandNotificationHelper.cancelLiveIsland(context)
                })
            }
            return LinearLayout(context).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(dp(16), dp(12), dp(16), dp(14))
                addView(label("今日续费  ·  $total", 17), -1, dp(36))
                addView(ScrollView(context).apply { addView(list) },
                    -1, minOf(dp(44) * apps.size, metrics.heightPixels / 2))
                addView(View(context), -1, dp(10))
                addView(actions, -1, WRAP_CONTENT)
            }
        }

        private fun render(open: Boolean) {
            expanded = open
            animator?.cancel()
            val content = if (open) card() else pill()
            content.measure(
                View.MeasureSpec.makeMeasureSpec(width,
                    if (open) View.MeasureSpec.EXACTLY else View.MeasureSpec.AT_MOST), 0)
            val w = content.measuredWidth
            val h = content.measuredHeight
            val oldW = surface.width
            val oldH = surface.height
            surface.removeAllViews()
            surface.addView(content, FrameLayout.LayoutParams(w, h, Gravity.TOP or Gravity.CENTER_HORIZONTAL))
            surface.background = GradientDrawable().apply {
                if (open) {
                    orientation = GradientDrawable.Orientation.TL_BR
                    colors = intArrayOf(0xF3383C49.toInt(), 0xF214151D.toInt(), 0xF21E2531.toInt())
                } else setColor(Color.parseColor("#0D0E12"))
                cornerRadius = dp(if (open) 26 else 18).toFloat()
                setStroke(dp(1), if (open) 0x42FFFFFF else Color.parseColor("#2A2D38"))
            }
            if (oldW == 0) {
                surface.layoutParams = FrameLayout.LayoutParams(w, h)
                return
            }
            content.alpha = 0f
            animator = ValueAnimator.ofFloat(0f, 1f).apply {
                duration = 240
                interpolator = DecelerateInterpolator()
                addUpdateListener {
                    val t = it.animatedFraction
                    content.alpha = t
                    surface.layoutParams = FrameLayout.LayoutParams(
                        oldW + ((w - oldW) * t).roundToInt(),
                        oldH + ((h - oldH) * t).roundToInt()
                    )
                }
                start()
            }
        }
    }
}
