package com.faradaymicrosystems.showcase;

import android.app.Activity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.view.Gravity;
import android.widget.TextView;

/** Starts the little server, then opens Showcase in Chrome, which does the AR. */
public class MainActivity extends Activity {
    int tries = 0;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 33) requestNotifications();
        ShareService.start(this);
        open();
    }

    void requestNotifications() {
        String p = "android.permission.POST_NOTIFICATIONS";
        if (checkSelfPermission(p) != 0 && !getPreferences(0).getBoolean("asked", false)) {
            getPreferences(0).edit().putBoolean("asked", true).apply();
            waiting = true;                            // carry on once you have answered
            requestPermissions(new String[] { p }, 1);
        }
    }

    @Override public void onRequestPermissionsResult(int code, String[] p, int[] r) { waiting = false; open(); }

    boolean waiting = false;

    void open() {
        if (waiting || isFinishing()) return;
        if (!ShareService.running) {
            if (tries++ > 50) { say("Showcase couldn't start. Close it, then open it again."); return; }
            new Handler().postDelayed(new Runnable() { public void run() { open(); } }, 100);
            return;
        }
        Intent i = new Intent(Intent.ACTION_VIEW, Uri.parse("http://localhost:" + Server.PORT + "/"));
        i.setPackage("com.android.chrome");
        i.putExtra("com.android.browser.application_id", getPackageName());     // reuse one tab each time
        try { startActivity(i); finish(); }
        catch (ActivityNotFoundException e) { say("Showcase needs Google Chrome for AR. Install or enable Chrome, then open Showcase again."); }
    }

    void say(String t) {
        TextView v = new TextView(this);
        v.setText(t); v.setTextSize(18); v.setGravity(Gravity.CENTER); v.setPadding(64, 64, 64, 64);
        setContentView(v);
    }
}
