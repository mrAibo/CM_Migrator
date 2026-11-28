package com.ibm.ecm.migration;

import com.sun.net.httpserver.HttpServer;

import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.InetSocketAddress;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.Properties;

/** Regression: X-Forwarded-For must only be trusted when webgui.trustProxy=true. */
public final class AuthHandlerProxyTrustTest {
    private static int failures = 0;

    public static void main(String[] args) throws Exception {
        // trustProxy=true first: lockout keys are the forwarded IPs, not 127.0.0.1.
        try (Server s = new Server(true)) {
            for (int i = 0; i < 5; i++) s.call("10.0.0.1", "wrong");
            check("trusted proxy: locked IP stays locked", s.call("10.0.0.1", "secret") == 401);
            check("trusted proxy: other forwarded IP is not locked", s.call("10.0.0.2", "secret") == 200);
        }
        try (Server s = new Server(false)) {
            for (int i = 0; i < 5; i++) s.call("10.1.0." + i, "wrong");
            check("untrusted: rotating X-Forwarded-For cannot dodge lockout", s.call("10.1.0.99", "secret") == 401);
        }
        if (failures > 0) throw new AssertionError(failures + " check(s) failed");
        System.out.println("AuthHandlerProxyTrustTest: PASS");
    }

    private static void check(String name, boolean ok) {
        System.out.println((ok ? "PASS " : "FAIL ") + name);
        if (!ok) failures++;
    }

    private static final class Server implements AutoCloseable {
        private final HttpServer http;

        Server(boolean trustProxy) throws Exception {
            Properties p = new Properties();
            p.setProperty("webgui.auth.enabled", "true");
            p.setProperty("webgui.admin.user", "admin");
            p.setProperty("webgui.admin.password", "secret");
            p.setProperty("webgui.trustProxy", String.valueOf(trustProxy));
            http = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
            http.createContext("/", new AuthHandler(ex -> {
                ex.sendResponseHeaders(200, -1);
                ex.close();
            }, p));
            http.start();
        }

        int call(String forwardedFor, String password) throws Exception {
            URL url = new URL("http://127.0.0.1:" + http.getAddress().getPort() + "/");
            HttpURLConnection c = (HttpURLConnection) url.openConnection();
            c.setRequestProperty("X-Forwarded-For", forwardedFor);
            String token = Base64.getEncoder().encodeToString(("admin:" + password).getBytes(StandardCharsets.UTF_8));
            c.setRequestProperty("Authorization", "Basic " + token);
            int code = c.getResponseCode();
            InputStream body = code >= 400 ? c.getErrorStream() : c.getInputStream();
            if (body != null) body.close();
            c.disconnect();
            return code;
        }

        @Override
        public void close() {
            http.stop(0);
        }
    }
}
