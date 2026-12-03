package lab.status;

import com.sun.net.httpserver.HttpExchange;
import com.sun.net.httpserver.HttpServer;

import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;

/**
 * Tiny HTTP service with no third-party runtime dependencies.
 * GET /health and GET /api/status return JSON. Anything else is a 404.
 */
public final class StatusApp {

    private StatusApp() {
    }

    public static void main(String[] args) throws Exception {
        int port = Integer.parseInt(System.getenv().getOrDefault("PORT", "8080"));
        HttpServer server = start(port);
        Runtime.getRuntime().addShutdownHook(new Thread(() -> server.stop(0)));
        System.out.printf("status-api listening on %d%n", server.getAddress().getPort());
        Thread.currentThread().join();
    }

    static HttpServer start(int port) throws IOException {
        HttpServer server = HttpServer.create(new InetSocketAddress(port), 0);
        server.createContext("/", StatusApp::handle);
        server.start();
        return server;
    }

    static void handle(HttpExchange exchange) throws IOException {
        try {
            String path = exchange.getRequestURI().getPath();
            if (!"GET".equals(exchange.getRequestMethod())) {
                write(exchange, 405, "{\"error\":\"method not allowed\"}");
                return;
            }
            if ("/health".equals(path)) {
                write(exchange, 200, StatusService.healthJson());
                return;
            }
            if ("/api/status".equals(path)) {
                write(exchange, 200, StatusService.statusJson());
                return;
            }
            write(exchange, 404, "{\"error\":\"not found\"}");
        } finally {
            exchange.close();
        }
    }

    private static void write(HttpExchange exchange, int status, String body) throws IOException {
        byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
        exchange.getResponseHeaders().set("Content-Type", "application/json; charset=utf-8");
        exchange.sendResponseHeaders(status, bytes.length);
        exchange.getResponseBody().write(bytes);
    }
}
