package com.example.backend.security;

import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;

import static org.assertj.core.api.Assertions.assertThat;

class RateLimiterTest {

    /** 時刻を進められる Clock */
    static class MutableClock extends Clock {
        Instant now = Instant.parse("2026-01-01T00:00:00Z");

        @Override public ZoneId getZone() { return ZoneId.of("UTC"); }
        @Override public Clock withZone(ZoneId zone) { return this; }
        @Override public Instant instant() { return now; }

        void advance(Duration d) { now = now.plus(d); }
    }

    final MutableClock clock = new MutableClock();
    final RateLimiter limiter = new RateLimiter(clock);
    final Duration window = Duration.ofMinutes(15);

    @Test
    void limitsWithinWindowAndRecoversAfterIt() {
        for (int i = 0; i < 3; i++) {
            assertThat(limiter.tryAcquire("k", 3, window)).isTrue();
        }
        assertThat(limiter.tryAcquire("k", 3, window)).isFalse();

        clock.advance(Duration.ofMinutes(15));
        assertThat(limiter.tryAcquire("k", 3, window)).isTrue();
    }

    @Test
    void slidingWindowForgetsOnlyOldEvents() {
        limiter.record("k");
        clock.advance(Duration.ofMinutes(10));
        limiter.record("k");
        assertThat(limiter.isLimited("k", 2, window)).isTrue();

        clock.advance(Duration.ofMinutes(6)); // 1 件目だけ期間外
        assertThat(limiter.isLimited("k", 2, window)).isFalse();
        assertThat(limiter.isLimited("k", 1, window)).isTrue();
    }

    @Test
    void resetAndPurge() {
        limiter.record("a");
        limiter.record("b");
        limiter.reset("a");
        assertThat(limiter.isLimited("a", 1, window)).isFalse();

        assertThat(limiter.purge(window)).isZero();
        clock.advance(Duration.ofMinutes(16));
        assertThat(limiter.purge(window)).isEqualTo(1);
    }
}
