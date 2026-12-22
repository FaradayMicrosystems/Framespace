package com.faradaymicrosystems.showcase;

import android.app.Notification;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.app.Service;
import android.content.Context;
import android.content.Intent;
import android.hardware.camera2.CameraCharacteristics;
import android.hardware.camera2.CameraManager;
import android.os.Build;
import android.os.Handler;
import android.os.IBinder;
import android.util.SizeF;
import java.io.IOException;
import java.io.InputStream;

/** Keeps the server alive while you use Showcase in Chrome. Stops by itself 20 minutes after you last used it. */
public class ShareService extends Service {
    static volatile boolean running = false;
    static final String CHANNEL = "running", STOP = "stop";
    static final long IDLE_MS = 20 * 60 * 1000;
    static final int IMMUTABLE = 1 << 26;
    Server server;
    final Handler handler = new Handler();

    static void start(Context c) {
        Intent i = new Intent(c, ShareService.class);
        try {
            if (Build.VERSION.SDK_INT >= 26) Context.class.getMethod("startForegroundService", Intent.class).invoke(c, i);
            else c.startService(i);
        } catch (Exception e) { c.startService(i); }
    }

    @Override public int onStartCommand(Intent i, int flags, int id) {
        startForeground(1, note());
        if (i != null && STOP.equals(i.getAction())) { stopSelf(); return START_NOT_STICKY; }
        if (server == null) {
            try {
                String v;
                InputStream in = getAssets().open("www/VERSION");
                try { v = new String(Server.all(in, 100), "UTF-8").trim(); } finally { in.close(); }
                Server s = new Server(new Server.Files() { public InputStream open(String p) throws IOException { return getAssets().open("www/" + p); } }, v);
                s.cams = cams();
                s.start();
                server = s;
                running = true;
                handler.postDelayed(idle, 60000);
            } catch (IOException e) { stopSelf(); }
        }
        if (server != null) server.lastUsed = System.currentTimeMillis();
        return START_NOT_STICKY;
    }

    /** How wide each back camera sees, so Showcase can pick the widest. Reads lens data only: no camera is opened, no permission needed. */
    String cams() {
        StringBuilder o = new StringBuilder();
        try {
            CameraManager m = (CameraManager) getSystemService(CAMERA_SERVICE);
            for (String id : m.getCameraIdList()) {
                try {
                    CameraCharacteristics c = m.getCameraCharacteristics(id);
                    Integer face = c.get(CameraCharacteristics.LENS_FACING);
                    float[] f = c.get(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS);
                    SizeF s = c.get(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE);
                    if (face == null || face != CameraCharacteristics.LENS_FACING_BACK || f == null || f.length == 0 || f[0] <= 0 || s == null || !id.matches("[0-9]+")) continue;
                    double tan = Math.max(s.getWidth(), s.getHeight()) / 2.0 / f[0];
                    if (tan < 0.05 || tan > 5) continue;
                    o.append(o.length() == 0 ? "" : ",").append("{\"id\":\"").append(id).append("\",\"tan\":").append(tan).append("}");
                } catch (Exception e) { /* skip that camera */ }
            }
        } catch (Exception e) { /* Showcase guesses instead */ }
        return "[" + o + "]";
    }

    final Runnable idle = new Runnable() { public void run() {
        if (server != null && System.currentTimeMillis() - server.lastUsed > IDLE_MS) stopSelf();
        else handler.postDelayed(this, 60000);
    } };

    Notification note() {
        Notification.Builder b = new Notification.Builder(this);
        // Compiled against an older Android, so the Android 8+ channel calls go by name.
        if (Build.VERSION.SDK_INT >= 26) try {
            Class<?> ch = Class.forName("android.app.NotificationChannel");
            Object o = ch.getConstructor(String.class, CharSequence.class, int.class).newInstance(CHANNEL, "Showcase is running", 2);
            NotificationManager.class.getMethod("createNotificationChannel", ch).invoke(getSystemService(NOTIFICATION_SERVICE), o);
            Notification.Builder.class.getMethod("setChannelId", String.class).invoke(b, CHANNEL);
        } catch (Exception e) { /* shown without a channel */ }
        PendingIntent open = PendingIntent.getActivity(this, 0, new Intent(this, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK), IMMUTABLE);
        PendingIntent stop = PendingIntent.getService(this, 1, new Intent(this, ShareService.class).setAction(STOP), IMMUTABLE);
        return b.setSmallIcon(R.drawable.ic_note).setContentTitle("Showcase is running").setContentText("Tap to open").setContentIntent(open).setOngoing(true)
            .addAction(new Notification.Action.Builder(null, "Stop", stop).build()).build();
    }

    @Override public void onDestroy() {
        running = false;
        handler.removeCallbacks(idle);
        if (server != null) server.stop();
        server = null;
        super.onDestroy();
    }

    @Override public IBinder onBind(Intent i) { return null; }
}
