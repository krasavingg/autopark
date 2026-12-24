package com.krasavingg.tankobattler.push;
import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;

/** FCM click action: records the notice even when the Godot activity is already alive. */
public final class PushOpenActivity extends Activity {
    @Override public void onCreate(Bundle state) {
        super.onCreate(state);
        String id = getIntent().getStringExtra("noticeId");
        if (id != null && id.matches("[a-f0-9-]{36}")) {
            getSharedPreferences("tank_push", Context.MODE_PRIVATE).edit().putString("clicked", id).apply();
        }
        Intent launch = getPackageManager().getLaunchIntentForPackage(getPackageName());
        if (launch != null) {
            launch.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            startActivity(launch);
        }
        finish();
    }
}
