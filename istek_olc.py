"""127.0.0.1:18080'deki servise sırayla N istek atar; her yanıtın 200 ve "ok" olduğunu
kontrol eder, medyan ve p95 süreyi yazar. Süreye TCP bağlantısının kurulması da dahil."""
import http.client, statistics, sys, time
N = min(int(sys.argv[1]) if len(sys.argv) > 1 else 3000, 100_000)
sureler = []
for _ in range(N):
    t = time.perf_counter()
    c = http.client.HTTPConnection("127.0.0.1", 18080, timeout=2)
    c.request("GET", "/saglik")
    yanit = c.getresponse()
    govde = yanit.read()
    c.close()
    if yanit.status != 200 or not govde.startswith(b"ok"):
        sys.exit(f"geçersiz yanıt: {yanit.status} {govde[:40]!r}")
    sureler.append((time.perf_counter() - t) * 1e6)
sureler.sort()
p95 = sureler[max(0, int(len(sureler) * 0.95) - 1)]  # en yakın sıra yöntemi
print(f"n={N} medyan={statistics.median(sureler):.0f} µs p95={p95:.0f} µs")
