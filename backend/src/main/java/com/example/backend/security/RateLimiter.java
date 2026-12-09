package com.example.backend.security;

import org.springframework.stereotype.Component;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * キーごとに「直近 window の間に何回起きたか」を数える、メモリ上の簡易レートリミッター。
 *
 * サーバーを再起動するとリセットされ、複数台構成では台ごとに数える。
 * 本格的に運用する場合は Redis などの共有ストアに置き換える。
 */
@Component
public class RateLimiter {

    private final Map<String, Deque<Instant>> events = new ConcurrentHashMap<>();
    private final Clock clock;

    public RateLimiter(Clock clock) {
        this.clock = clock;
    }

    /** 直近 window の回数が max に達しているか */
    public boolean isLimited(String key, int max, Duration window) {
        Deque<Instant> q = events.get(key);
        if (q == null) {
            return false;
        }
        synchronized (q) {
            prune(q, window);
            return q.size() >= max;
        }
    }

    /** 1 回分を記録する */
    public void record(String key) {
        Deque<Instant> q = events.computeIfAbsent(key, k -> new ArrayDeque<>());
        synchronized (q) {
            q.addLast(clock.instant());
        }
    }

    /** 上限に達していなければ 1 回分を記録して true、達していれば false */
    public boolean tryAcquire(String key, int max, Duration window) {
        Deque<Instant> q = events.computeIfAbsent(key, k -> new ArrayDeque<>());
        synchronized (q) {
            prune(q, window);
            if (q.size() >= max) {
                return false;
            }
            q.addLast(clock.instant());
            return true;
        }
    }

    public void reset(String key) {
        events.remove(key);
    }

    /** 定期削除: window より古い記録だけのキーを捨ててメモリを空ける */
    public int purge(Duration window) {
        int before = events.size();
        events.entrySet().removeIf(e -> {
            synchronized (e.getValue()) {
                prune(e.getValue(), window);
                return e.getValue().isEmpty();
            }
        });
        return before - events.size();
    }

    private void prune(Deque<Instant> q, Duration window) {
        Instant threshold = clock.instant().minus(window);
        while (!q.isEmpty() && !q.peekFirst().isAfter(threshold)) {
            q.pollFirst();
        }
    }
}
