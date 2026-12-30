.pragma library

// Bilingual (zh_CN + en_US) Harmattan UI string & date formatter for MeFish 2.0 (ES5 compatible).

var STR = {
    // Panels
    "applications": ["Applications", "应用程序"],
    "overview": ["Overview", "多任务"],
    "today": ["Today", "今日"],
    "no_open_apps": ["No open apps", "没有打开的应用"],
    "done": ["Done", "完成"],
    "close_all": ["Close all", "全部关闭"],
    "new_folder": ["New folder", "新建文件夹"],
    "folder": ["Folder", "文件夹"],
    "drag_into_folder_hint": ["Drag apps onto this folder in edit mode", "编辑模式下可将应用拖入此文件夹"],
    "customize": ["Customize", "个性化当前屏"],
    "home_settings": ["Home settings", "桌面与壳层设置"],
    "search": ["Search", "搜索"],
    "close": ["Close", "关闭"],
    "cancel": ["Cancel", "取消"],
    "uninstall": ["Uninstall", "卸载"],
    "uninstall_confirm": ["Uninstall \"%1\"?", "确定要卸载“%1”吗？"],
    "application_sub": ["Application", "应用程序"],
    "web_sub": ["Web", "网页搜索"],
    "search_web_for": ["Search web for \"%1\"", "搜索网页“%1”"],
    "back_to_top": ["Back to top", "回到顶部"],

    // Today
    "notifications": ["Notifications", "通知"],
    "clear": ["Clear", "清除"],
    "agenda": ["Agenda & alarms", "日程与闹钟"],
    "alarm_label": ["Alarm", "闹钟"],
    "all_day": ["All day", "全天"],
    "now_playing": ["Now playing", "正在播放"],
    "feed": ["Feed", "订阅动态"],
    "feeds": ["Feeds", "订阅源"],
    "settings": ["Settings", "设置"],
    "refresh": ["Refresh", "刷新"],
    "updating": ["Updating...", "更新中..."],
    "today_empty_hint": ["Hold Today to manage Feeds & Home settings.", "长按空白处可管理订阅源与桌面设置。"],
    "more_items": ["+%1 more", "另有 %1 条"],

    // Status Menu (sysuid) & Power Menu
    "status_menu": ["Status & connections", "状态与连接"],
    "profile_ringing": ["Ringing", "响铃"],
    "profile_silent": ["Silent", "静音"],
    "profile_beep": ["Beep", "蜂鸣"],
    "volume": ["Volume", "音量"],
    "media_volume": ["Media volume", "媒体音量"],
    "ringing_volume": ["Ringing volume", "铃声音量"],
    "muted": ["Muted", "静音"],
    "brightness": ["Brightness", "屏幕亮度"],
    "auto_brightness": ["Auto", "自动"],
    "internet_connection": ["Internet connection", "互联网连接"],
    "connected": ["Connected", "已连接"],
    "enabled_label": ["On", "已开启"],
    "wlan": ["WLAN", "无线局域网"],
    "wlan_off": ["Off", "已关闭"],
    "wlan_not_connected": ["Not connected", "未连接"],
    "mobile_data": ["Mobile data", "移动数据"],
    "bluetooth": ["Bluetooth", "蓝牙"],
    "location": ["Location", "定位"],
    "flashlight": ["Flashlight", "手电筒"],
    "flight_mode": ["Flight mode", "飞行模式"],
    "power_save": ["Power save", "省电模式"],
    "open_system_settings": ["System Settings", "打开系统设置"],
    "ql_phone": ["Phone", "电话"],
    "ql_messages": ["Messages", "消息"],
    "ql_browser": ["Browser", "浏览器"],
    "ql_camera": ["Camera", "相机"],
    "power_menu_title": ["Device controls", "电源与设备"],
    "power_off": ["Power off", "关机"],
    "reboot": ["Reboot", "重启"],
    "lock_screen": ["Lock screen", "锁定屏幕"],
    "ongoing_call": ["Call in progress — tap to return", "通话进行中 — 点击返回通话"],
    "swipe_to_unlock": ["Swipe from any edge to unlock", "向任意方向滑动解锁"],

    // Settings categories
    "sec_system_title": ["Harmattan System Shell", "Harmattan 系统壳层"],
    "sec_system_active": ["Active — Harmattan Swipe UI shell enabled", "已启用 — Harmattan 全局 UI/UX 运行中"],
    "sec_system_standalone": ["Standalone preview — tap to enable system shell", "独立预览模式 — 点击配置系统级接管"],
    "sec_appearance_title": ["Appearance & language", "外观与语言"],
    "sec_appearance_sub": ["Language, sizes, icons, haptics, gestures", "界面语言、缩放、图标风格、震动与手势"],
    "sec_statusbar_title": ["Status bar", "状态栏"],
    "sec_statusbar_n9": ["Nokia N9 Harmattan status bar (5G/BT/carrier)", "Nokia N9 状态栏（支持 5G/蓝牙/运营商）"],
    "sec_statusbar_sfos": ["Sailfish OS system status bar", "Sailfish 原生状态栏"],
    "sec_apps_title": ["Applications", "应用网格"],
    "sec_apps_sub": ["Badges, hide & rename apps", "通知角标、隐藏与重命名应用"],
    "sec_apps_hidden": ["%1 hidden apps", "已隐藏 %1 个应用"],
    "sec_overview_title": ["Overview", "多任务视图"],
    "sec_overview_sub": ["Live windows, SFOS covers & Cover Actions", "实时窗口、SFOS 封面回退与快捷动作按钮"],
    "sec_today_title": ["Today", "今日视图"],
    "sec_today_sub_off": ["Wallpaper, calendar agenda, notifications, weather", "壁纸、日程闹钟、聚合通知与天气"],
    "sec_today_sub_wx": ["Weather: %1", "天气：%1"],
    "sec_feed_title": ["Feeds", "订阅源"],
    "sec_feed_sub_empty": ["Add RSS, Bluesky, Mastodon, YouTube", "添加 RSS、Bluesky、Mastodon、YouTube"],
    "sec_feed_sub_count": ["%1 feed sources", "已配置 %1 个订阅源"],
    "sec_about_title": ["About & backup", "关于与备份"],
    "sec_about_sub": ["MeFish %1, backup/restore & swipe tour", "版本 %1、桌面备份恢复与滑动向导"],

    // Shell module switches
    "mod_home": ["Harmattan Home screen", "Harmattan 三联屏主桌面"],
    "mod_home_sub": ["Applications, Overview & Today replace stock Jolla Home", "接管主桌面应用网格、多任务与今日视图"],
    "mod_swipe": ["1:1 \"Swipe!\" window transitions", "1:1 全局跟手缩放转场（Swipe!）"],
    "mod_swipe_sub": ["Edge swipe shrinks live app into Overview card & hides bottom white bars", "边缘返回实时缩小飞入多任务卡片，并隐藏底部原生白条"],
    "mod_topmenu": ["Harmattan Status Menu (Tap Bar)", "Harmattan 状态功能表（顶栏单击）"],
    "mod_topmenu_sub": ["Authentic N9 Blanco hairline list menu (Profile/Volume, WLAN, Cellular, BT, Media)", "纯正 N9 Blanco 黑色分割线列表菜单（情景/音量、互联网、蓝牙、亮度）"],
    "mod_banners": ["Harmattan EventBanner", "Harmattan 顶部全宽通知横幅"],
    "mod_banners_sub": ["Flush full-width pitch-black N9 MBanner replacing white Silica popups", "纯正 N9 顶部全宽纯黑通知条（替换原生白色悬浮弹窗）"],
    "mod_volume": ["Harmattan Volume & Power UI", "Harmattan 顶部音量条与电源菜单"],
    "mod_volume_sub": ["N9 top volume strip and long-press power key dialog", "接管实体音量键顶部刻度条与长按电源键菜单"],
    "mod_lockscreen": ["Harmattan Lock Screen", "Harmattan 经典锁屏界面"],
    "mod_lockscreen_sub": ["Lower-left Nokia Pure clock, Blanco event rows, upward Quick Launch & any-edge unlock", "左下大号时钟+通知胶囊+上推快捷栏+任意方向解锁（保留指纹密码）"],
    "mod_dock": ["Quick Launch Bar (Swipe up & hold)", "Harmattan 底部上滑驻留快捷栏（Dock）"],
    "mod_dock_sub": ["Swipe up from bottom edge & hold anywhere for Phone, Messages, Browser & Camera", "在任意应用、桌面或锁屏底部上滑并驻留弹出 4 图标快捷栏"]
};

function t(isZh, key, arg1) {
    var pair = STR[key];
    var s = pair ? (isZh ? pair[1] : pair[0]) : key;
    if (arg1 !== undefined) {
        s = s.replace("%1", String(arg1));
    }
    return s;
}

var EN_DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
var ZH_DAYS = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"];
var EN_MONTHS = ["January", "February", "March", "April", "May", "June",
                 "July", "August", "September", "October", "November", "December"];

function formatDateDay(d, isZh) {
    if (!d) d = new Date();
    return isZh ? ZH_DAYS[d.getDay()] : EN_DAYS[d.getDay()];
}

function formatDateFull(d, isZh) {
    if (!d) d = new Date();
    if (isZh) {
        return d.getFullYear() + "年" + (d.getMonth() + 1) + "月" + d.getDate() + "日";
    }
    return d.getDate() + " " + EN_MONTHS[d.getMonth()] + " " + d.getFullYear();
}
