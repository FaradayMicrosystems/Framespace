package com.faradaymicrosystems.showcase;

import java.io.BufferedInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.NetworkInterface;
import java.net.ServerSocket;
import java.net.Socket;
import java.net.URLDecoder;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.TreeSet;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

/**
 * The phone side of Showcase. Serves the app's own pages to Chrome on this phone (http://localhost:47800, which
 * Chrome treats as secure, so AR is allowed) and passes messages to the headset over Wi-Fi.
 * Listens on this phone only. Plain Java with no Android classes, so it can be tested on a computer.
 */
public class Server {
    public interface Files { InputStream open(String path) throws IOException; }

    public static final int PORT = 47800, HEADSET_PORT = 47810;
    static final int MAX_BODY = 8 * 1024 * 1024, MAX_REPLY = 32 * 1024 * 1024;
    final Files files;
    final String version;
    final ExecutorService pool = Executors.newFixedThreadPool(16);
    /** The back cameras' real view angles as JSON, filled in by the Android app: [{"id":"2","tan":1.25}]. */
    public volatile String cams = "[]";
    ServerSocket socket;
    public volatile long lastUsed = System.currentTimeMillis();

    public Server(Files files, String version) { this.files = files; this.version = version; }

    public void start() throws IOException {
        socket = new ServerSocket();
        socket.setReuseAddress(true);
        socket.bind(new InetSocketAddress(InetAddress.getByName("127.0.0.1"), PORT), 50);
        Thread t = new Thread(new Runnable() { public void run() {
            while (!socket.isClosed()) {
                try {
                    final Socket s = socket.accept();
                    pool.execute(new Runnable() { public void run() { serve(s); } });
                } catch (IOException e) { /* closed, or one bad connection */ }
            }
        } }, "showcase-server");
        t.setDaemon(true);
        t.start();
    }

    public void stop() { try { socket.close(); } catch (IOException e) { } pool.shutdownNow(); }

    void serve(Socket s) {
        try {
            s.setSoTimeout(15000);
            InputStream in = new BufferedInputStream(s.getInputStream());
            OutputStream out = s.getOutputStream();
            String first = line(in);
            if (first == null) return;
            String[] f = first.split(" ");
            Map<String, String> h = new HashMap<String, String>();
            for (String l = line(in); l != null && !l.isEmpty() && h.size() < 100; l = line(in)) {
                int i = l.indexOf(':');
                if (i > 0) h.put(l.substring(0, i).trim().toLowerCase(), l.substring(i + 1).trim());
            }
            if (f.length < 2) { json(out, 400, "{\"error\":\"Bad request\"}"); return; }
            // Only our own page may talk to this server: no other address, and no other website open in Chrome.
            String host = String.valueOf(h.get("host"));
            if (!host.equals("localhost:" + PORT) && !host.equals("127.0.0.1:" + PORT)) { json(out, 403, "{\"error\":\"Wrong host\"}"); return; }
            lastUsed = System.currentTimeMillis();
            int q = f[1].indexOf('?');
            String path = q < 0 ? f[1] : f[1].substring(0, q), query = q < 0 ? "" : f[1].substring(q + 1);
            if (path.startsWith("/app/") || path.startsWith("/lan/")) {
                if (!"1".equals(h.get("x-showcase"))) { json(out, 403, "{\"error\":\"Not allowed\"}"); return; }
                api(f[0], path, query, h, in, out);
            } else page(path, out);
        } catch (Exception e) { /* the page went away mid-request */ }
        finally { try { s.close(); } catch (IOException e) { } }
    }

    void api(String method, String path, String query, Map<String, String> h, InputStream in, OutputStream out) throws IOException {
        if (path.equals("/app/info")) { json(out, 200, "{\"native\":true,\"version\":\"" + version + "\",\"cams\":" + cams + "}"); return; }
        if (path.equals("/lan/scan")) { json(out, 200, "{\"headsets\":" + scan() + "}"); return; }
        if (!path.equals("/lan/req")) { json(out, 404, "{\"error\":\"Not found\"}"); return; }
        String ip = param(query, "ip"), to = param(query, "path"), code = h.get("x-framespace-code");
        if (!isHome(ip) || !to.matches("/fs/[a-z]+(\\?id=[A-Za-z0-9%._-]*)?")) { json(out, 400, "{\"error\":\"That isn't a home network address.\"}"); return; }
        int len = number(h.get("content-length"));
        if (len > MAX_BODY) { json(out, 413, "{\"error\":\"Too big to send.\"}"); return; }
        byte[] body = read(in, len);
        Reply r;
        try { r = ask(ip, method.equals("POST") ? "POST" : "GET", to, code == null ? "" : code.replaceAll("[^0-9]", ""), body, 3000, 20000); }
        catch (IOException e) { json(out, 502, "{\"error\":\"Can't reach the headset. Is Framespace open, with Sharing on, on the same Wi-Fi?\"}"); return; }
        head(out, r.status, "application/json; charset=utf-8", r.body.length);
        out.write(r.body); out.flush();
    }

    void page(String path, OutputStream out) throws IOException {
        if (path.equals("/")) path = "/index.html";
        if (path.contains("..") || !path.matches("/[A-Za-z0-9._/-]+")) { json(out, 404, "{}"); return; }
        byte[] b;
        try { InputStream in = files.open(path.substring(1)); try { b = all(in, MAX_REPLY); } finally { in.close(); } }
        catch (IOException e) { json(out, 404, "{}"); return; }
        String type = path.endsWith(".html") ? "text/html" : path.endsWith(".js") ? "text/javascript" : path.endsWith(".css") ? "text/css" : "text/plain";
        head(out, 200, type + "; charset=utf-8", b.length);
        out.write(b); out.flush();
    }

    // ------------------------------------------------------------ the headset
    static class Reply { int status; byte[] body; }

    static Reply ask(String ip, String method, String path, String code, byte[] body, int connectMs, int readMs) throws IOException {
        Socket s = new Socket();
        try {
            s.connect(new InetSocketAddress(InetAddress.getByName(ip), HEADSET_PORT), connectMs);
            s.setSoTimeout(readMs);
            OutputStream out = s.getOutputStream();
            out.write((method + " " + path + " HTTP/1.1\r\nHost: " + ip + "\r\nX-Framespace-Code: " + code + "\r\nContent-Length: " + body.length + "\r\nConnection: close\r\n\r\n").getBytes("UTF-8"));
            out.write(body); out.flush();
            InputStream in = new BufferedInputStream(s.getInputStream());
            String first = line(in);
            if (first == null || !first.startsWith("HTTP/1.1 ")) throw new IOException("not a headset");
            Reply r = new Reply();
            r.status = number(first.substring(9, Math.min(12, first.length())));
            int len = -1;
            for (String l = line(in); l != null && !l.isEmpty(); l = line(in)) if (l.toLowerCase().startsWith("content-length:")) len = number(l.substring(15).trim());
            if (len < 0 || len > MAX_REPLY) throw new IOException("bad length");
            r.body = read(in, len);
            return r;
        } finally { s.close(); }
    }

    /** Looks for Framespace on every address of the Wi-Fi this phone is on (takes about 2 seconds). */
    static String scan() throws IOException {
        TreeSet<String> nets = new TreeSet<String>();
        for (NetworkInterface n : Collections.list(NetworkInterface.getNetworkInterfaces())) {
            if (!n.isUp() || n.isLoopback()) continue;
            for (InetAddress a : Collections.list(n.getInetAddresses())) if (a instanceof Inet4Address && isHome(a.getHostAddress())) nets.add(a.getHostAddress().substring(0, a.getHostAddress().lastIndexOf('.') + 1));
        }
        final List<String> found = Collections.synchronizedList(new ArrayList<String>());
        ExecutorService ex = Executors.newFixedThreadPool(64);
        for (String net : nets) for (int i = 1; i < 255; i++) {
            final String ip = net + i;
            ex.execute(new Runnable() { public void run() {
                try {
                    Reply r = ask(ip, "GET", "/fs/hello", "", new byte[0], 500, 1500);
                    String b = new String(r.body, "UTF-8");
                    if (r.status == 200 && b.contains("\"app\":\"Framespace\"")) found.add("{\"ip\":\"" + ip + "\",\"hello\":" + b + "}");
                } catch (IOException e) { /* nobody there */ }
            } });
        }
        ex.shutdown();
        try { ex.awaitTermination(12, TimeUnit.SECONDS); } catch (InterruptedException e) { }
        ex.shutdownNow();
        synchronized (found) { return found.toString(); }
    }

    /** Private addresses only, so this can't be used to reach the internet. */
    static boolean isHome(String ip) {
        if (!ip.matches("\\d{1,3}(\\.\\d{1,3}){3}")) return false;
        String[] p = ip.split("\\.");
        int a = number(p[0]), b = number(p[1]);
        for (String x : p) if (number(x) > 255) return false;
        return a == 10 || (a == 192 && b == 168) || (a == 172 && b >= 16 && b < 32);
    }

    // ------------------------------------------------------------ small HTTP bits
    static int number(String s) { try { return Math.max(0, Integer.parseInt(s)); } catch (NumberFormatException e) { return 0; } }

    static String param(String query, String key) throws IOException {
        for (String kv : query.split("&")) if (kv.startsWith(key + "=")) return URLDecoder.decode(kv.substring(key.length() + 1), "UTF-8");
        return "";
    }

    static String line(InputStream in) throws IOException {
        ByteArrayOutputStream b = new ByteArrayOutputStream();
        for (int c = in.read(); c != '\n'; c = in.read()) {
            if (c < 0) return b.size() == 0 ? null : b.toString("UTF-8");
            if (c != '\r') b.write(c);
            if (b.size() > 16384) throw new IOException("line too long");
        }
        return b.toString("UTF-8");
    }

    static byte[] read(InputStream in, int n) throws IOException {
        byte[] b = new byte[n];
        for (int i = 0; i < n; ) { int r = in.read(b, i, n - i); if (r < 0) throw new IOException("cut off"); i += r; }
        return b;
    }

    static byte[] all(InputStream in, int max) throws IOException {
        ByteArrayOutputStream b = new ByteArrayOutputStream();
        byte[] buf = new byte[65536];
        for (int r = in.read(buf); r >= 0; r = in.read(buf)) { b.write(buf, 0, r); if (b.size() > max) throw new IOException("too big"); }
        return b.toByteArray();
    }

    static void head(OutputStream out, int status, String type, int len) throws IOException {
        out.write(("HTTP/1.1 " + status + " OK\r\nContent-Type: " + type + "\r\nContent-Length: " + len + "\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nConnection: close\r\n\r\n").getBytes("UTF-8"));
    }

    static void json(OutputStream out, int status, String body) throws IOException { byte[] b = body.getBytes("UTF-8"); head(out, status, "application/json; charset=utf-8", b.length); out.write(b); out.flush(); }

    /** Run on a computer (tests): java Server <web folder> <version> */
    public static void main(final String[] a) throws Exception {
        new Server(new Files() { public InputStream open(String p) throws IOException { return new java.io.FileInputStream(new java.io.File(a[0], p)); } }, a[1]).start();
        System.out.println("ready");
        Thread.sleep(Long.MAX_VALUE);
    }
}
