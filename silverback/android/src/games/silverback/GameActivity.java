package games.silverback;

import android.app.Activity;
import android.app.AlertDialog;
import android.graphics.Color;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowInsets;
import android.view.WindowInsetsController;
import android.view.WindowManager;
import android.webkit.RenderProcessGoneDetail;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.util.Collections;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Runs the packaged web game full screen. Every request is answered from assets/www. */
public class GameActivity extends Activity {
    // Reserved by Google for in-app content, so it can never reach a real site.
    private static final String HOST = "appassets.androidplatform.net";
    private static final String START = "https://" + HOST + "/index.html";
    // Import maps and top-level await arrived in Chromium 89.
    private static final int MIN_CHROMIUM = 89;

    private WebView web;
    private int crashes;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            getWindow().getAttributes().layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES;
        }
        open();
    }

    private void open() {
        web = new WebView(this);
        web.setBackgroundColor(Color.rgb(10, 15, 12));
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        web.setHapticFeedbackEnabled(false);
        web.setOnLongClickListener(v -> true);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        s.setAllowContentAccess(false);
        web.setWebViewClient(new Client());
        setContentView(web, new ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
        hideBars();
        if (tooOld(s.getUserAgentString())) {
            stop(R.string.old_webview);
            return;
        }
        if (crashes > 3) {
            stop(R.string.crashed);
            return;
        }
        web.loadUrl(START);
        web.requestFocus();
    }

    private void stop(int message) {
        new AlertDialog.Builder(this).setMessage(message).setCancelable(false)
                .setPositiveButton(R.string.close, (d, w) -> finish()).show();
    }

    private static boolean tooOld(String agent) {
        Matcher m = Pattern.compile("Chrome/(\\d+)").matcher(agent);
        return m.find() && Integer.parseInt(m.group(1)) < MIN_CHROMIUM;
    }

    @SuppressWarnings("deprecation")
    private void hideBars() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            getWindow().setDecorFitsSystemWindows(false);
            WindowInsetsController c = getWindow().getInsetsController();
            if (c != null) {
                c.setSystemBarsBehavior(
                        WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
                c.hide(WindowInsets.Type.systemBars());
            }
        } else {
            getWindow().getDecorView().setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    | View.SYSTEM_UI_FLAG_LAYOUT_STABLE | View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    | View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION);
        }
    }

    @Override
    public void onWindowFocusChanged(boolean focus) {
        super.onWindowFocusChanged(focus);
        if (focus) hideBars();
    }

    /** The game closes a menu or pauses; on the title screen it answers "exit". */
    @Override
    @SuppressWarnings("deprecation")
    public void onBackPressed() {
        web.evaluateJavascript("window.__back ? __back() : 'exit'", r -> {
            if ("\"exit\"".equals(r)) moveTaskToBack(true);
        });
    }

    @Override
    protected void onPause() {
        web.onPause(); // the page sees visibilitychange, then pauses the game and its sound
        super.onPause();
    }

    @Override
    protected void onResume() {
        super.onResume();
        web.onResume();
        hideBars();
    }

    @Override
    protected void onDestroy() {
        web.destroy();
        super.onDestroy();
    }

    private final class Client extends WebViewClient {
        @Override
        public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
            Uri u = r.getUrl();
            if ("data".equals(u.getScheme())) return null;
            String path = u.getPath();
            if (HOST.equals(u.getHost()) && path != null && !path.contains("..")) {
                try {
                    return new WebResourceResponse(mime(path), text(path) ? "utf-8" : null,
                            getAssets().open("www" + path));
                } catch (IOException missing) {
                    // falls through to 404
                }
            }
            return new WebResourceResponse("text/plain", "utf-8", 404, "Not Found",
                    Collections.emptyMap(), new ByteArrayInputStream(new byte[0]));
        }

        @Override
        public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
            return !HOST.equals(r.getUrl().getHost());
        }

        /** Android can kill the page's process to free memory; start it again from the save. */
        @Override
        public boolean onRenderProcessGone(WebView v, RenderProcessGoneDetail d) {
            if (v == web) {
                ((ViewGroup) v.getParent()).removeView(v);
                v.destroy();
                if (d.didCrash()) crashes++;
                open();
            }
            return true;
        }

        private String mime(String p) {
            if (p.endsWith(".html")) return "text/html";
            if (p.endsWith(".js")) return "text/javascript";
            if (p.endsWith(".css")) return "text/css";
            if (p.endsWith(".woff2")) return "font/woff2";
            return "text/plain";
        }

        private boolean text(String p) {
            return !p.endsWith(".woff2");
        }
    }
}
