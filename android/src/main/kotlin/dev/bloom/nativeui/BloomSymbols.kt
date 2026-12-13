package dev.bloom.nativeui

import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.vectorResource

/**
 * SF Symbol names mapped to Google's Material Symbols (Rounded), shipped as
 * vector drawables (`res/drawable/bloom_sym_*`), per Android's guidance to use
 * Material Symbols vector drawables in place of material-icons-extended.
 * Each entry has an outline and a filled variant (`_fill`).
 */
internal object BloomSymbols {
    private val map: Map<String, Pair<Int, Int>> = mapOf(
        "house" to (R.drawable.bloom_sym_home to R.drawable.bloom_sym_home_fill),
        "magnifyingglass" to (R.drawable.bloom_sym_search to R.drawable.bloom_sym_search_fill),
        "sun.max" to (R.drawable.bloom_sym_light_mode to R.drawable.bloom_sym_light_mode_fill),
        "sun.min" to (R.drawable.bloom_sym_light_mode to R.drawable.bloom_sym_light_mode_fill),
        "sun.horizon" to (R.drawable.bloom_sym_wb_twilight to R.drawable.bloom_sym_wb_twilight_fill),
        "sunrise" to (R.drawable.bloom_sym_wb_twilight to R.drawable.bloom_sym_wb_twilight_fill),
        "sunset" to (R.drawable.bloom_sym_wb_twilight to R.drawable.bloom_sym_wb_twilight_fill),
        "moon" to (R.drawable.bloom_sym_dark_mode to R.drawable.bloom_sym_dark_mode_fill),
        "moon.stars" to (R.drawable.bloom_sym_bedtime to R.drawable.bloom_sym_bedtime_fill),
        "moon.zzz" to (R.drawable.bloom_sym_bedtime to R.drawable.bloom_sym_bedtime_fill),
        "sparkles" to (R.drawable.bloom_sym_auto_awesome to R.drawable.bloom_sym_auto_awesome_fill),
        "sparkle" to (R.drawable.bloom_sym_auto_awesome to R.drawable.bloom_sym_auto_awesome_fill),
        "chart.line.uptrend.xyaxis" to (R.drawable.bloom_sym_trending_up to R.drawable.bloom_sym_trending_up_fill),
        "chart.line.downtrend.xyaxis" to (R.drawable.bloom_sym_trending_down to R.drawable.bloom_sym_trending_down_fill),
        "chart.bar" to (R.drawable.bloom_sym_bar_chart to R.drawable.bloom_sym_bar_chart_fill),
        "chart.pie" to (R.drawable.bloom_sym_pie_chart to R.drawable.bloom_sym_pie_chart_fill),
        "waveform" to (R.drawable.bloom_sym_graphic_eq to R.drawable.bloom_sym_graphic_eq_fill),
        "pause" to (R.drawable.bloom_sym_pause to R.drawable.bloom_sym_pause_fill),
        "play" to (R.drawable.bloom_sym_play_arrow to R.drawable.bloom_sym_play_arrow_fill),
        "stop" to (R.drawable.bloom_sym_stop to R.drawable.bloom_sym_stop_fill),
        "forward" to (R.drawable.bloom_sym_fast_forward to R.drawable.bloom_sym_fast_forward_fill),
        "backward" to (R.drawable.bloom_sym_fast_rewind to R.drawable.bloom_sym_fast_rewind_fill),
        "shuffle" to (R.drawable.bloom_sym_shuffle to R.drawable.bloom_sym_shuffle_fill),
        "repeat" to (R.drawable.bloom_sym_repeat to R.drawable.bloom_sym_repeat_fill),
        "wind" to (R.drawable.bloom_sym_air to R.drawable.bloom_sym_air_fill),
        "drop" to (R.drawable.bloom_sym_water_drop to R.drawable.bloom_sym_water_drop_fill),
        "leaf" to (R.drawable.bloom_sym_eco to R.drawable.bloom_sym_eco_fill),
        "flame" to (R.drawable.bloom_sym_local_fire_department to R.drawable.bloom_sym_local_fire_department_fill),
        "heart" to (R.drawable.bloom_sym_favorite to R.drawable.bloom_sym_favorite_fill),
        "star" to (R.drawable.bloom_sym_star to R.drawable.bloom_sym_star_fill),
        "bed.double" to (R.drawable.bloom_sym_bed to R.drawable.bloom_sym_bed_fill),
        "figure.walk" to (R.drawable.bloom_sym_directions_walk to R.drawable.bloom_sym_directions_walk_fill),
        "figure.run" to (R.drawable.bloom_sym_directions_run to R.drawable.bloom_sym_directions_run_fill),
        "figure.mind.and.body" to (R.drawable.bloom_sym_self_improvement to R.drawable.bloom_sym_self_improvement_fill),
        "dumbbell" to (R.drawable.bloom_sym_fitness_center to R.drawable.bloom_sym_fitness_center_fill),
        "bell" to (R.drawable.bloom_sym_notifications to R.drawable.bloom_sym_notifications_fill),
        "bell.slash" to (R.drawable.bloom_sym_notifications_off to R.drawable.bloom_sym_notifications_off_fill),
        "gear" to (R.drawable.bloom_sym_settings to R.drawable.bloom_sym_settings_fill),
        "gearshape" to (R.drawable.bloom_sym_settings to R.drawable.bloom_sym_settings_fill),
        "person" to (R.drawable.bloom_sym_person to R.drawable.bloom_sym_person_fill),
        "person.crop.circle" to (R.drawable.bloom_sym_account_circle to R.drawable.bloom_sym_account_circle_fill),
        "person.circle" to (R.drawable.bloom_sym_account_circle to R.drawable.bloom_sym_account_circle_fill),
        "person.2" to (R.drawable.bloom_sym_group to R.drawable.bloom_sym_group_fill),
        "person.badge.plus" to (R.drawable.bloom_sym_person_add to R.drawable.bloom_sym_person_add_fill),
        "plus" to (R.drawable.bloom_sym_add to R.drawable.bloom_sym_add_fill),
        "plus.circle" to (R.drawable.bloom_sym_add_circle to R.drawable.bloom_sym_add_circle_fill),
        "minus" to (R.drawable.bloom_sym_remove to R.drawable.bloom_sym_remove_fill),
        "minus.circle" to (R.drawable.bloom_sym_do_not_disturb_on to R.drawable.bloom_sym_do_not_disturb_on_fill),
        "xmark" to (R.drawable.bloom_sym_close to R.drawable.bloom_sym_close_fill),
        "xmark.circle" to (R.drawable.bloom_sym_cancel to R.drawable.bloom_sym_cancel_fill),
        "checkmark" to (R.drawable.bloom_sym_check to R.drawable.bloom_sym_check_fill),
        "checkmark.circle" to (R.drawable.bloom_sym_check_circle to R.drawable.bloom_sym_check_circle_fill),
        "circle" to (R.drawable.bloom_sym_circle to R.drawable.bloom_sym_circle_fill),
        "ellipsis" to (R.drawable.bloom_sym_more_horiz to R.drawable.bloom_sym_more_horiz_fill),
        "ellipsis.circle" to (R.drawable.bloom_sym_more_horiz to R.drawable.bloom_sym_more_horiz_fill),
        "square.and.pencil" to (R.drawable.bloom_sym_edit_square to R.drawable.bloom_sym_edit_square_fill),
        "pencil" to (R.drawable.bloom_sym_edit to R.drawable.bloom_sym_edit_fill),
        "trash" to (R.drawable.bloom_sym_delete to R.drawable.bloom_sym_delete_fill),
        "square.and.arrow.up" to (R.drawable.bloom_sym_ios_share to R.drawable.bloom_sym_ios_share_fill),
        "square.and.arrow.down" to (R.drawable.bloom_sym_download to R.drawable.bloom_sym_download_fill),
        "arrow.up.right" to (R.drawable.bloom_sym_north_east to R.drawable.bloom_sym_north_east_fill),
        "arrow.up.right.circle" to (R.drawable.bloom_sym_north_east to R.drawable.bloom_sym_north_east_fill),
        "arrow.left" to (R.drawable.bloom_sym_arrow_back to R.drawable.bloom_sym_arrow_back_fill),
        "arrow.right" to (R.drawable.bloom_sym_arrow_forward to R.drawable.bloom_sym_arrow_forward_fill),
        "arrow.up" to (R.drawable.bloom_sym_arrow_upward to R.drawable.bloom_sym_arrow_upward_fill),
        "arrow.down" to (R.drawable.bloom_sym_arrow_downward to R.drawable.bloom_sym_arrow_downward_fill),
        "arrow.clockwise" to (R.drawable.bloom_sym_refresh to R.drawable.bloom_sym_refresh_fill),
        "arrow.triangle.2.circlepath" to (R.drawable.bloom_sym_sync to R.drawable.bloom_sym_sync_fill),
        "chevron.left" to (R.drawable.bloom_sym_chevron_left to R.drawable.bloom_sym_chevron_left_fill),
        "chevron.right" to (R.drawable.bloom_sym_chevron_right to R.drawable.bloom_sym_chevron_right_fill),
        "chevron.down" to (R.drawable.bloom_sym_expand_more to R.drawable.bloom_sym_expand_more_fill),
        "chevron.up" to (R.drawable.bloom_sym_expand_less to R.drawable.bloom_sym_expand_less_fill),
        "calendar" to (R.drawable.bloom_sym_calendar_today to R.drawable.bloom_sym_calendar_today_fill),
        "clock" to (R.drawable.bloom_sym_schedule to R.drawable.bloom_sym_schedule_fill),
        "timer" to (R.drawable.bloom_sym_timer to R.drawable.bloom_sym_timer_fill),
        "stopwatch" to (R.drawable.bloom_sym_timer to R.drawable.bloom_sym_timer_fill),
        "alarm" to (R.drawable.bloom_sym_alarm to R.drawable.bloom_sym_alarm_fill),
        "hourglass" to (R.drawable.bloom_sym_hourglass_empty to R.drawable.bloom_sym_hourglass_empty_fill),
        "bookmark" to (R.drawable.bloom_sym_bookmark to R.drawable.bloom_sym_bookmark_fill),
        "book" to (R.drawable.bloom_sym_menu_book to R.drawable.bloom_sym_menu_book_fill),
        "doc.text" to (R.drawable.bloom_sym_description to R.drawable.bloom_sym_description_fill),
        "doc.on.doc" to (R.drawable.bloom_sym_content_copy to R.drawable.bloom_sym_content_copy_fill),
        "folder" to (R.drawable.bloom_sym_folder to R.drawable.bloom_sym_folder_fill),
        "photo" to (R.drawable.bloom_sym_image to R.drawable.bloom_sym_image_fill),
        "camera" to (R.drawable.bloom_sym_photo_camera to R.drawable.bloom_sym_photo_camera_fill),
        "mic" to (R.drawable.bloom_sym_mic to R.drawable.bloom_sym_mic_fill),
        "music.note" to (R.drawable.bloom_sym_music_note to R.drawable.bloom_sym_music_note_fill),
        "headphones" to (R.drawable.bloom_sym_headphones to R.drawable.bloom_sym_headphones_fill),
        "speaker.wave.2" to (R.drawable.bloom_sym_volume_up to R.drawable.bloom_sym_volume_up_fill),
        "speaker.slash" to (R.drawable.bloom_sym_volume_off to R.drawable.bloom_sym_volume_off_fill),
        "cloud" to (R.drawable.bloom_sym_cloud to R.drawable.bloom_sym_cloud_fill),
        "cloud.rain" to (R.drawable.bloom_sym_rainy to R.drawable.bloom_sym_rainy_fill),
        "cloud.sun" to (R.drawable.bloom_sym_partly_cloudy_day to R.drawable.bloom_sym_partly_cloudy_day_fill),
        "snowflake" to (R.drawable.bloom_sym_ac_unit to R.drawable.bloom_sym_ac_unit_fill),
        "bolt" to (R.drawable.bloom_sym_bolt to R.drawable.bloom_sym_bolt_fill),
        "thermometer" to (R.drawable.bloom_sym_thermostat to R.drawable.bloom_sym_thermostat_fill),
        "umbrella" to (R.drawable.bloom_sym_umbrella to R.drawable.bloom_sym_umbrella_fill),
        "tree" to (R.drawable.bloom_sym_park to R.drawable.bloom_sym_park_fill),
        "mountain.2" to (R.drawable.bloom_sym_landscape to R.drawable.bloom_sym_landscape_fill),
        "water.waves" to (R.drawable.bloom_sym_waves to R.drawable.bloom_sym_waves_fill),
        "lock" to (R.drawable.bloom_sym_lock to R.drawable.bloom_sym_lock_fill),
        "lock.open" to (R.drawable.bloom_sym_lock_open to R.drawable.bloom_sym_lock_open_fill),
        "key" to (R.drawable.bloom_sym_key to R.drawable.bloom_sym_key_fill),
        "envelope" to (R.drawable.bloom_sym_mail to R.drawable.bloom_sym_mail_fill),
        "phone" to (R.drawable.bloom_sym_call to R.drawable.bloom_sym_call_fill),
        "message" to (R.drawable.bloom_sym_chat to R.drawable.bloom_sym_chat_fill),
        "bubble.left" to (R.drawable.bloom_sym_chat_bubble to R.drawable.bloom_sym_chat_bubble_fill),
        "link" to (R.drawable.bloom_sym_link to R.drawable.bloom_sym_link_fill),
        "globe" to (R.drawable.bloom_sym_public to R.drawable.bloom_sym_public_fill),
        "map" to (R.drawable.bloom_sym_map to R.drawable.bloom_sym_map_fill),
        "location" to (R.drawable.bloom_sym_location_on to R.drawable.bloom_sym_location_on_fill),
        "mappin" to (R.drawable.bloom_sym_location_on to R.drawable.bloom_sym_location_on_fill),
        "cart" to (R.drawable.bloom_sym_shopping_cart to R.drawable.bloom_sym_shopping_cart_fill),
        "bag" to (R.drawable.bloom_sym_shopping_bag to R.drawable.bloom_sym_shopping_bag_fill),
        "creditcard" to (R.drawable.bloom_sym_credit_card to R.drawable.bloom_sym_credit_card_fill),
        "gift" to (R.drawable.bloom_sym_redeem to R.drawable.bloom_sym_redeem_fill),
        "tag" to (R.drawable.bloom_sym_sell to R.drawable.bloom_sym_sell_fill),
        "eye" to (R.drawable.bloom_sym_visibility to R.drawable.bloom_sym_visibility_fill),
        "eye.slash" to (R.drawable.bloom_sym_visibility_off to R.drawable.bloom_sym_visibility_off_fill),
        "info.circle" to (R.drawable.bloom_sym_info to R.drawable.bloom_sym_info_fill),
        "exclamationmark.triangle" to (R.drawable.bloom_sym_warning to R.drawable.bloom_sym_warning_fill),
        "questionmark.circle" to (R.drawable.bloom_sym_help to R.drawable.bloom_sym_help_fill),
        "list.bullet" to (R.drawable.bloom_sym_format_list_bulleted to R.drawable.bloom_sym_format_list_bulleted_fill),
        "square.grid.2x2" to (R.drawable.bloom_sym_grid_view to R.drawable.bloom_sym_grid_view_fill),
        "slider.horizontal.3" to (R.drawable.bloom_sym_tune to R.drawable.bloom_sym_tune_fill),
        "line.3.horizontal" to (R.drawable.bloom_sym_menu to R.drawable.bloom_sym_menu_fill),
        "line.3.horizontal.decrease" to (R.drawable.bloom_sym_filter_list to R.drawable.bloom_sym_filter_list_fill),
        "hand.thumbsup" to (R.drawable.bloom_sym_thumb_up to R.drawable.bloom_sym_thumb_up_fill),
        "wifi" to (R.drawable.bloom_sym_wifi to R.drawable.bloom_sym_wifi_fill),
        "iphone" to (R.drawable.bloom_sym_smartphone to R.drawable.bloom_sym_smartphone_fill),
        "paintbrush" to (R.drawable.bloom_sym_brush to R.drawable.bloom_sym_brush_fill),
        "paintpalette" to (R.drawable.bloom_sym_palette to R.drawable.bloom_sym_palette_fill),
        "paperplane" to (R.drawable.bloom_sym_send to R.drawable.bloom_sym_send_fill),
        "flag" to (R.drawable.bloom_sym_flag to R.drawable.bloom_sym_flag_fill),
        "pin" to (R.drawable.bloom_sym_push_pin to R.drawable.bloom_sym_push_pin_fill),
        "brain" to (R.drawable.bloom_sym_psychology to R.drawable.bloom_sym_psychology_fill),
        "cup.and.saucer" to (R.drawable.bloom_sym_coffee to R.drawable.bloom_sym_coffee_fill),
        "fork.knife" to (R.drawable.bloom_sym_restaurant to R.drawable.bloom_sym_restaurant_fill),
        "car" to (R.drawable.bloom_sym_directions_car to R.drawable.bloom_sym_directions_car_fill),
        "airplane" to (R.drawable.bloom_sym_flight to R.drawable.bloom_sym_flight_fill),
        "building.2" to (R.drawable.bloom_sym_apartment to R.drawable.bloom_sym_apartment_fill),
        "graduationcap" to (R.drawable.bloom_sym_school to R.drawable.bloom_sym_school_fill),
        "pills" to (R.drawable.bloom_sym_medication to R.drawable.bloom_sym_medication_fill),
        "cross.case" to (R.drawable.bloom_sym_medical_services to R.drawable.bloom_sym_medical_services_fill),
        "stethoscope" to (R.drawable.bloom_sym_stethoscope to R.drawable.bloom_sym_stethoscope_fill),
        "scissors" to (R.drawable.bloom_sym_content_cut to R.drawable.bloom_sym_content_cut_fill),
        "square.and.arrow.up.on.square" to (R.drawable.bloom_sym_share to R.drawable.bloom_sym_share_fill),
    )

    /** Resource ids for [name]: exact match, then without `.fill`, then
     *  dropping trailing segments (`person.crop.circle.badge` → `person.crop.circle`). */
    fun resolve(name: String?): Pair<Int, Int>? {
        if (name.isNullOrEmpty()) return null
        var key = name.removeSuffix(".fill")
        map[name]?.let { return it }
        while (true) {
            map[key]?.let { return it }
            val cut = key.lastIndexOf('.')
            if (cut <= 0) return null
            key = key.substring(0, cut).removeSuffix(".fill")
        }
    }
}

/**
 * The icon for an SF Symbol name: a Material Symbol when one is mapped (filled
 * when [filled] or when the name ends in `.fill`), else the legacy
 * [BloomIconMapper] icon.
 */
@Composable
internal fun bloomIcon(name: String?, filled: Boolean = false): ImageVector? {
    val ids = BloomSymbols.resolve(name) ?: return BloomIconMapper.resolve(name)
    val useFill = filled || name!!.endsWith(".fill")
    val resId = if (useFill) ids.second else ids.first
    val resources = LocalContext.current.resources
    // The composable vectorResource remembers one icon per call site, so a
    // tab flipping between its outline and filled icon parsed XML on every
    // switch. The symbols use fixed colors and are tinted at draw time, so
    // one parsed vector per resource serves every theme.
    return BloomVectorCache.getOrPut(resId) { ImageVector.vectorResource(null, resources, resId) }
}

private val BloomVectorCache = java.util.concurrent.ConcurrentHashMap<Int, ImageVector>()
