package dev.bloom.nativeui

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.rounded.ArrowBack
import androidx.compose.material.icons.automirrored.rounded.ArrowForward
import androidx.compose.material.icons.automirrored.rounded.ExitToApp
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowLeft
import androidx.compose.material.icons.automirrored.rounded.KeyboardArrowRight
import androidx.compose.material.icons.automirrored.rounded.List
import androidx.compose.material.icons.automirrored.rounded.Send
import androidx.compose.material.icons.rounded.AccountCircle
import androidx.compose.material.icons.rounded.Add
import androidx.compose.material.icons.rounded.AddCircle
import androidx.compose.material.icons.rounded.Build
import androidx.compose.material.icons.rounded.Call
import androidx.compose.material.icons.rounded.Check
import androidx.compose.material.icons.rounded.CheckCircle
import androidx.compose.material.icons.rounded.Clear
import androidx.compose.material.icons.rounded.Close
import androidx.compose.material.icons.rounded.Create
import androidx.compose.material.icons.rounded.DateRange
import androidx.compose.material.icons.rounded.Delete
import androidx.compose.material.icons.rounded.Done
import androidx.compose.material.icons.rounded.Edit
import androidx.compose.material.icons.rounded.Email
import androidx.compose.material.icons.rounded.Face
import androidx.compose.material.icons.rounded.Favorite
import androidx.compose.material.icons.rounded.Home
import androidx.compose.material.icons.rounded.Info
import androidx.compose.material.icons.rounded.KeyboardArrowDown
import androidx.compose.material.icons.rounded.KeyboardArrowUp
import androidx.compose.material.icons.rounded.LocationOn
import androidx.compose.material.icons.rounded.Lock
import androidx.compose.material.icons.rounded.MailOutline
import androidx.compose.material.icons.rounded.Menu
import androidx.compose.material.icons.rounded.MoreVert
import androidx.compose.material.icons.rounded.Notifications
import androidx.compose.material.icons.rounded.Person
import androidx.compose.material.icons.rounded.Phone
import androidx.compose.material.icons.rounded.Place
import androidx.compose.material.icons.rounded.PlayArrow
import androidx.compose.material.icons.rounded.Refresh
import androidx.compose.material.icons.rounded.Search
import androidx.compose.material.icons.rounded.Settings
import androidx.compose.material.icons.rounded.Share
import androidx.compose.material.icons.rounded.ShoppingCart
import androidx.compose.material.icons.rounded.Star
import androidx.compose.material.icons.rounded.ThumbUp
import androidx.compose.material.icons.rounded.Warning
import androidx.compose.ui.graphics.vector.ImageVector

/**
 * O(1) lookup mapping SF Symbol names to Material Rounded [ImageVector]s
 * using only `material-icons-core` (avoiding the ~35MB extended icon pack
 * for fast Android builds).
 */
internal object BloomIconMapper {
    private val map: Map<String, ImageVector> = hashMapOf(
        "house" to Icons.Rounded.Home,
        "house.fill" to Icons.Rounded.Home,
        "magnifyingglass" to Icons.Rounded.Search,
        "plus" to Icons.Rounded.Add,
        "plus.circle" to Icons.Rounded.AddCircle,
        "plus.circle.fill" to Icons.Rounded.AddCircle,
        "checkmark" to Icons.Rounded.Check,
        "checkmark.circle" to Icons.Rounded.CheckCircle,
        "checkmark.circle.fill" to Icons.Rounded.CheckCircle,
        "done" to Icons.Rounded.Done,
        "xmark" to Icons.Rounded.Close,
        "xmark.circle" to Icons.Rounded.Clear,
        "xmark.circle.fill" to Icons.Rounded.Clear,
        "chevron.left" to Icons.AutoMirrored.Rounded.KeyboardArrowLeft,
        "chevron.right" to Icons.AutoMirrored.Rounded.KeyboardArrowRight,
        "chevron.up" to Icons.Rounded.KeyboardArrowUp,
        "chevron.down" to Icons.Rounded.KeyboardArrowDown,
        "arrow.left" to Icons.AutoMirrored.Rounded.ArrowBack,
        "arrow.right" to Icons.AutoMirrored.Rounded.ArrowForward,
        "arrow.up" to Icons.Rounded.KeyboardArrowUp,
        "arrow.down" to Icons.Rounded.KeyboardArrowDown,
        "arrow.clockwise" to Icons.Rounded.Refresh,
        "ellipsis" to Icons.Rounded.MoreVert,
        "ellipsis.circle" to Icons.Rounded.MoreVert,
        "line.3.horizontal" to Icons.Rounded.Menu,
        "bell" to Icons.Rounded.Notifications,
        "bell.fill" to Icons.Rounded.Notifications,
        "envelope" to Icons.Rounded.Email,
        "envelope.fill" to Icons.Rounded.Email,
        "envelope.open" to Icons.Rounded.MailOutline,
        "paperplane" to Icons.AutoMirrored.Rounded.Send,
        "paperplane.fill" to Icons.AutoMirrored.Rounded.Send,
        "phone" to Icons.Rounded.Phone,
        "phone.fill" to Icons.Rounded.Call,
        "play" to Icons.Rounded.PlayArrow,
        "play.fill" to Icons.Rounded.PlayArrow,
        "play.rectangle" to Icons.Rounded.PlayArrow,
        "pencil" to Icons.Rounded.Edit,
        "pencil.circle" to Icons.Rounded.Create,
        "trash" to Icons.Rounded.Delete,
        "trash.fill" to Icons.Rounded.Delete,
        "square.and.arrow.up" to Icons.Rounded.Share,
        "arrow.right.square" to Icons.AutoMirrored.Rounded.ExitToApp,
        "heart" to Icons.Rounded.Favorite,
        "heart.fill" to Icons.Rounded.Favorite,
        "star" to Icons.Rounded.Star,
        "star.fill" to Icons.Rounded.Star,
        "sparkles" to Icons.Rounded.Star,
        "gear" to Icons.Rounded.Settings,
        "gearshape" to Icons.Rounded.Settings,
        "gearshape.fill" to Icons.Rounded.Settings,
        "wrench" to Icons.Rounded.Build,
        "person" to Icons.Rounded.Person,
        "person.fill" to Icons.Rounded.Person,
        "person.crop.circle" to Icons.Rounded.AccountCircle,
        "face.smiling" to Icons.Rounded.Face,
        "lock" to Icons.Rounded.Lock,
        "lock.fill" to Icons.Rounded.Lock,
        "info.circle" to Icons.Rounded.Info,
        "info.circle.fill" to Icons.Rounded.Info,
        "exclamationmark.triangle" to Icons.Rounded.Warning,
        "exclamationmark.triangle.fill" to Icons.Rounded.Warning,
        "list.bullet" to Icons.AutoMirrored.Rounded.List,
        "calendar" to Icons.Rounded.DateRange,
        "map" to Icons.Rounded.Place,
        "map.fill" to Icons.Rounded.Place,
        "location" to Icons.Rounded.LocationOn,
        "location.fill" to Icons.Rounded.LocationOn,
        "mappin" to Icons.Rounded.Place,
        "cart" to Icons.Rounded.ShoppingCart,
        "cart.fill" to Icons.Rounded.ShoppingCart,
        "chart.bar" to Icons.AutoMirrored.Rounded.List,
        "hand.thumbsup" to Icons.Rounded.ThumbUp,
    )

    fun resolve(name: String?): ImageVector? {
        if (name.isNullOrEmpty()) return null
        return map[name] ?: map[name.removeSuffix(".fill")]
    }
}
