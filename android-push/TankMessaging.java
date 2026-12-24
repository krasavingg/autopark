package com.krasavingg.tankobattler.push;
import android.content.Context;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;

public final class TankMessaging extends FirebaseMessagingService {
    @Override public void onNewToken(String token) {
        getSharedPreferences("tank_push", Context.MODE_PRIVATE).edit().putString("token", token).apply();
    }
    @Override public void onMessageReceived(RemoteMessage message) {
        // Notification messages received while foregrounded are handled by the
        // game WebSocket. The Firebase SDK displays background notifications.
    }
}
