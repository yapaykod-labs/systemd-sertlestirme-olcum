#!/usr/bin/env python3
"""Deney servisi: yalnızca 127.0.0.1'de dinleyen küçük bir not kuyruğu.

GET  /saglik  -> "ok" ve yapılandırmadan okunan servis adı
POST /not     -> gövdeyi durum dizinindeki notlar.txt dosyasının sonuna ekler
GET  /notlar  -> kaç not birikti
"""
import os
from http.server import BaseHTTPRequestHandler, HTTPServer

PORT = int(os.environ.get("YK_PORT", "18080"))
# systemd StateDirectory= / ConfigurationDirectory= verirse bu değişkenleri doldurur.
DURUM = os.environ.get("STATE_DIRECTORY", os.path.expanduser("~/.local/state/notkuyrugu"))
AYAR = os.path.join(os.environ.get("CONFIGURATION_DIRECTORY",
                                   os.path.expanduser("~/.config/notkuyrugu")), "notkuyrugu.conf")


def ayar_oku():
    with open(AYAR, encoding="utf-8") as f:
        for satir in f:
            if satir.startswith("ad="):
                return satir.split("=", 1)[1].strip()
    return "adsız"


class Isleyici(BaseHTTPRequestHandler):
    def _cevap(self, kod, metin):
        veri = metin.encode()
        self.send_response(kod)
        self.send_header("Content-Length", str(len(veri)))
        self.end_headers()
        self.wfile.write(veri)

    def do_GET(self):
        if self.path == "/saglik":
            self._cevap(200, f"ok {ayar_oku()}\n")
        elif self.path == "/notlar":
            yol = os.path.join(DURUM, "notlar.txt")
            sayi = sum(1 for _ in open(yol, encoding="utf-8")) if os.path.exists(yol) else 0
            self._cevap(200, f"{sayi}\n")
        else:
            self._cevap(404, "yok\n")

    def do_POST(self):
        if self.path != "/not":
            return self._cevap(404, "yok\n")
        uzunluk = min(int(self.headers.get("Content-Length", "0")), 4096)
        govde = self.rfile.read(uzunluk).decode("utf-8", "replace").replace("\n", " ")
        os.makedirs(DURUM, exist_ok=True)
        with open(os.path.join(DURUM, "notlar.txt"), "a", encoding="utf-8") as f:
            f.write(govde + "\n")
        self._cevap(201, "eklendi\n")

    def log_message(self, *a):
        pass


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", PORT), Isleyici).serve_forever()
