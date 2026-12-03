package lab.status;

import java.io.IOException;
import java.io.InputStream;
import java.net.InetAddress;
import java.util.Properties;

/**
 * Pure responses for the status service. Kept separate from the HTTP server
 * so unit tests do not need to open a socket.
 */
public final class StatusService {

    static final String SERVICE = "status-api";

    private StatusService() {
    }

    public static String healthJson() {
        return "{\"status\":\"UP\",\"service\":\"" + SERVICE + "\"}";
    }

    public static String statusJson() {
        return "{\"service\":\"" + SERVICE + "\""
                + ",\"version\":\"" + jsonEscape(version()) + "\""
                + ",\"hostname\":\"" + jsonEscape(hostname()) + "\""
                + ",\"status\":\"UP\"}";
    }

    static String version() {
        Properties properties = new Properties();
        try (InputStream in = StatusService.class.getResourceAsStream("/app.properties")) {
            if (in == null) {
                return "unknown";
            }
            properties.load(in);
        } catch (IOException ex) {
            return "unknown";
        }
        String version = properties.getProperty("version", "unknown").trim();
        if (version.isEmpty() || version.startsWith("${")) {
            return "unknown";
        }
        return version;
    }

    static String hostname() {
        String fromEnv = System.getenv("HOSTNAME");
        if (fromEnv != null && !fromEnv.isBlank()) {
            return fromEnv;
        }
        try {
            return InetAddress.getLocalHost().getHostName();
        } catch (Exception ex) {
            return "unknown";
        }
    }

    static String jsonEscape(String value) {
        return value.replace("\\", "\\\\").replace("\"", "\\\"");
    }
}
