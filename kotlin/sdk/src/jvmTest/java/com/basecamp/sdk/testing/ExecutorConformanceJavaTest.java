package com.basecamp.sdk.testing;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

import java.time.Duration;
import org.junit.jupiter.api.Test;

/** Java source can name the conformance suite's case budget. */
class ExecutorConformanceJavaTest {
    @Test
    void aJavaDurationReachesTheSuite() {
        IllegalArgumentException e = assertThrows(
            IllegalArgumentException.class,
            () -> ExecutorConformance.check(Duration.ZERO, baseUrl -> {
                throw new AssertionError("the suite started on a budget of zero");
            }));
        assertEquals("caseTimeout must be positive, not 0s", e.getMessage());
    }
}
