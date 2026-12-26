package com.krasavingg.tankobattler.push;

import android.Manifest;
import android.app.Activity;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageManager;
import android.os.Build;
import com.google.firebase.messaging.FirebaseMessaging;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

/** Native bridge. FCM displays notification payloads in the background;
 * foreground events are displayed by the authenticated game WebSocket. */
public final class TankPush extends GodotPlugin {
    private static final String CHANNEL = "tankobattler";
    private static final String PREFS = "tank_push";
    private volatile boolean fetching = false;
    private volatile String tokenStatus = "WAITING";
    public TankPush(Godot godot) { super(godot); }
    @Override public String getPluginName() { return "TankPush"; }

    /** Store identity is advisory: Android may report no installer on sideloads. */
    @UsedByGodot public String releaseChannel() {
        Activity a = getActivity();
        if (a == null) return "unknown";
        String installer = null;
        try {
            PackageManager pm = a.getPackageManager();
            installer = Build.VERSION.SDK_INT >= 30
                ? pm.getInstallSourceInfo(a.getPackageName()).getInstallingPackageName()
                : pm.getInstallerPackageName(a.getPackageName());
        } catch (PackageManager.NameNotFoundException | RuntimeException ignored) {}
        if ("ru.vk.store".equals(installer)) return "rustore";
        if ("com.android.vending".equals(installer)) return "google_play";
        int id = a.getResources().getIdentifier("tank_release_channel", "string", a.getPackageName());
        String hint = id == 0 ? "" : a.getString(id);
        return "rustore".equals(hint) || "google_play".equals(hint) ? hint : "unknown";
    }
    @UsedByGodot public int installedVersionCode() {
        Activity a = getActivity();
        if (a == null) return 0;
        try {
            android.content.pm.PackageInfo info = a.getPackageManager().getPackageInfo(a.getPackageName(), 0);
            long code = Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
            return code > 0 && code <= 2100000000L ? (int)code : 0;
        } catch (PackageManager.NameNotFoundException | RuntimeException ignored) { return 0; }
    }
    @UsedByGodot public String installedVersionName() {
        Activity a = getActivity();
        if (a == null) return "";
        try {
            String name = a.getPackageManager().getPackageInfo(a.getPackageName(), 0).versionName;
            return name == null ? "" : name;
        } catch (PackageManager.NameNotFoundException | RuntimeException ignored) { return ""; }
    }

    @UsedByGodot public void refreshToken() {
        Activity a = getActivity();
        if (a == null || fetching) return;
        fetching = true;
        tokenStatus = "WAITING";
        a.runOnUiThread(() -> {
            try {
                NotificationManager mgr = a.getSystemService(NotificationManager.class);
                if (Build.VERSION.SDK_INT >= 26 && mgr != null) {
                    mgr.createNotificationChannel(new NotificationChannel(CHANNEL, "Танкобатлер", NotificationManager.IMPORTANCE_DEFAULT));
                }
                FirebaseMessaging.getInstance().getToken().addOnCompleteListener(result -> {
                    fetching = false;
                    if (result.isSuccessful() && result.getResult() != null) {
                        a.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString("token", result.getResult()).apply();
                        tokenStatus = "READY";
                    } else {
                        tokenStatus = "TOKEN_FAILED";
                        android.util.Log.w("TankPush", "FCM token request failed");
                    }
                });
            } catch (RuntimeException e) { fetching = false; tokenStatus = "INIT_FAILED"; android.util.Log.w("TankPush", "Firebase initialization failed"); }
        });
    }
    @UsedByGodot public String tokenState() { return tokenStatus; }
    @UsedByGodot public String currentToken() {
        Activity a = getActivity();
        return a == null ? "" : a.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("token", "");
    }
    @UsedByGodot public boolean notificationsAllowed() {
        Activity a = getActivity();
        if (a == null) return false;
        NotificationManager mgr = a.getSystemService(NotificationManager.class);
        return mgr != null && mgr.areNotificationsEnabled() && (Build.VERSION.SDK_INT < 33 || a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED);
    }
    @UsedByGodot public void requestPermission() {
        Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> {
            if (Build.VERSION.SDK_INT >= 33 && a.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                a.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, 5505);
            } else if (!notificationsAllowed()) {
                Intent intent = new Intent(android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS);
                intent.putExtra(android.provider.Settings.EXTRA_APP_PACKAGE, a.getPackageName());
                a.startActivity(intent);
            }
        });
    }
    @UsedByGodot public String takeNotice() {
        Activity a = getActivity();
        if (a == null) return "";
        android.content.SharedPreferences prefs = a.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        String id = prefs.getString("clicked", "");
        if (!id.isEmpty()) prefs.edit().remove("clicked").apply();
        return id;
    }
}

