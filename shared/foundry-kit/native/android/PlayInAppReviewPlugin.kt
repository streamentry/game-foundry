package com.streamentry.foundry

import android.app.Activity
import com.google.android.play.core.review.ReviewManagerFactory
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Minimal Google Play In-App Review bridge for Godot 4.7.2 Android exports.
 * Exposed to GDScript as singleton "PlayInAppReview" with method `request_review()`.
 * Eligibility, cooldown (120 days), and once-per-version gating live in `review_gate.gd`.
 * Never retries on failure or suppression.
 */
class PlayInAppReviewPlugin(godot: Godot) : GodotPlugin(godot) {
    override fun getPluginName(): String = "PlayInAppReview"

    @UsedByGodot
    fun request_review() {
        val act: Activity = activity ?: return
        act.runOnUiThread {
            val manager = ReviewManagerFactory.create(act)
            manager.requestReviewFlow().addOnCompleteListener { task ->
                if (!task.isSuccessful) return@addOnCompleteListener
                val reviewInfo = task.result ?: return@addOnCompleteListener
                manager.launchReviewFlow(act, reviewInfo)
            }
        }
    }
}
