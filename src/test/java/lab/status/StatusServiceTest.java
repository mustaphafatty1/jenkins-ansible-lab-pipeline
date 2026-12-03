package lab.status;

import org.junit.jupiter.api.Test;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

class StatusServiceTest {

    @Test
    void healthJsonReportsUp() {
        assertEquals("{\"status\":\"UP\",\"service\":\"status-api\"}", StatusService.healthJson());
    }

    @Test
    void versionIsReadFromPackagedProperties() {
        assertEquals("1.0.0", StatusService.version());
    }

    @Test
    void statusJsonIncludesIdentityFields() {
        String json = StatusService.statusJson();
        assertTrue(json.contains("\"service\":\"status-api\""));
        assertTrue(json.contains("\"version\":\"1.0.0\""));
        assertTrue(json.contains("\"status\":\"UP\""));
        assertTrue(json.contains("\"hostname\":\""));
        assertFalse(json.contains("${"));
    }

    @Test
    void jsonEscapeQuotesAndSlashes() {
        assertEquals("a\\\\b\\\"c", StatusService.jsonEscape("a\\b\"c"));
    }
}
